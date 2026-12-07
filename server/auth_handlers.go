package main

import (
	"context"
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"regexp"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/yataypak/HayChat/server/internal/auth"
)

const (
	accessTokenLifetime = 15 * time.Minute
	refreshTokenLifetime = 30 * 24 * time.Hour
	maxAuthBodyBytes = 16 * 1024
)

var usernamePattern = regexp.MustCompile(`^[a-zA-Z0-9_]{3,32}$`)

type credentialsRequest struct {
	Username    string `json:"username"`
	DisplayName string `json:"display_name"`
	Password    string `json:"password"`
	DeviceName  string `json:"device_name"`
	Platform    string `json:"platform"`
}

type refreshRequest struct {
	RefreshToken string `json:"refresh_token"`
}

type authResponse struct {
	OK           bool   `json:"ok"`
	AccountID    string `json:"account_id"`
	DeviceID     string `json:"device_id"`
	AccessToken  string `json:"access_token"`
	RefreshToken string `json:"refresh_token"`
	TokenType    string `json:"token_type"`
	ExpiresIn    int64  `json:"expires_in"`
}

type accessClaims struct {
	Subject  string `json:"sub"`
	DeviceID string `json:"did"`
	Session  string `json:"sid"`
	IssuedAt int64  `json:"iat"`
	Expires  int64  `json:"exp"`
}

func (a api) register(w http.ResponseWriter, r *http.Request) {
	var input credentialsRequest
	if !decodeAuthJSON(w, r, &input) {
		return
	}
	input.Username = strings.ToLower(strings.TrimSpace(input.Username))
	input.DisplayName = strings.TrimSpace(input.DisplayName)
	if !usernamePattern.MatchString(input.Username) || len(input.DisplayName) < 1 || len(input.DisplayName) > 80 {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_registration"})
		return
	}
	if !validDevice(input.DeviceName, input.Platform) {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_device"})
		return
	}
	if a.db == nil || len(a.tokenKey) < 32 {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "authentication_not_configured"})
		return
	}
	passwordHash, err := auth.HashPassword(input.Password)
	if err != nil {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_password"})
		return
	}
	accountID, err := newUUID()
	if err != nil { authInternalError(w); return }
	deviceID, err := newUUID()
	if err != nil { authInternalError(w); return }
	sessionID, err := newUUID()
	if err != nil { authInternalError(w); return }
	refreshToken, refreshHash, err := newRefreshToken()
	if err != nil { authInternalError(w); return }

	ctx, cancel := context.WithTimeout(r.Context(), 8*time.Second)
	defer cancel()
	tx, err := a.db.Begin(ctx)
	if err != nil { authInternalError(w); return }
	defer func() { _ = tx.Rollback(context.Background()) }()

	_, err = tx.Exec(ctx, `INSERT INTO accounts(id, username, phone_e164, display_name, password_hash)
		VALUES($1, $2, NULL, $3, $4)`, accountID, input.Username, input.DisplayName, passwordHash)
	if err != nil {
		var pgErr *pgconn.PgError
		if errors.As(err, &pgErr) && pgErr.Code == "23505" {
			writeJSON(w, http.StatusConflict, response{OK: false, Error: "username_unavailable"})
			return
		}
		authInternalError(w)
		return
	}
	if err = insertDeviceAndSession(ctx, tx, accountID, deviceID, sessionID, input, refreshHash); err != nil {
		authInternalError(w)
		return
	}
	if err = tx.Commit(ctx); err != nil { authInternalError(w); return }
	a.writeIssuedTokens(w, accountID, deviceID, sessionID, refreshToken)
}

func (a api) login(w http.ResponseWriter, r *http.Request) {
	var input credentialsRequest
	if !decodeAuthJSON(w, r, &input) { return }
	input.Username = strings.ToLower(strings.TrimSpace(input.Username))
	if !usernamePattern.MatchString(input.Username) || !validDevice(input.DeviceName, input.Platform) {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_login_request"})
		return
	}
	if a.db == nil || len(a.tokenKey) < 32 {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "authentication_not_configured"})
		return
	}
	ctx, cancel := context.WithTimeout(r.Context(), 8*time.Second)
	defer cancel()
	var accountID, passwordHash, status string
	err := a.db.QueryRow(ctx, `SELECT id::text, password_hash, status FROM accounts WHERE lower(username)=lower($1)`, input.Username).
		Scan(&accountID, &passwordHash, &status)
	if err != nil || status != "active" || !auth.VerifyPassword(input.Password, passwordHash) {
		writeJSON(w, http.StatusUnauthorized, response{OK: false, Error: "invalid_credentials"})
		return
	}
	deviceID, err := newUUID()
	if err != nil { authInternalError(w); return }
	sessionID, err := newUUID()
	if err != nil { authInternalError(w); return }
	refreshToken, refreshHash, err := newRefreshToken()
	if err != nil { authInternalError(w); return }

	tx, err := a.db.Begin(ctx)
	if err != nil { authInternalError(w); return }
	defer func() { _ = tx.Rollback(context.Background()) }()
	if err = insertDeviceAndSession(ctx, tx, accountID, deviceID, sessionID, input, refreshHash); err != nil {
		authInternalError(w)
		return
	}
	if err = tx.Commit(ctx); err != nil { authInternalError(w); return }
	a.writeIssuedTokens(w, accountID, deviceID, sessionID, refreshToken)
}

func (a api) refresh(w http.ResponseWriter, r *http.Request) {
	var input refreshRequest
	if !decodeAuthJSON(w, r, &input) { return }
	if len(input.RefreshToken) < 40 || len(input.RefreshToken) > 128 {
		writeJSON(w, http.StatusUnauthorized, response{OK: false, Error: "invalid_refresh_token"})
		return
	}
	if a.db == nil || len(a.tokenKey) < 32 {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "authentication_not_configured"})
		return
	}
	hash := sha256.Sum256([]byte(input.RefreshToken))
	ctx, cancel := context.WithTimeout(r.Context(), 8*time.Second)
	defer cancel()
	tx, err := a.db.Begin(ctx)
	if err != nil { authInternalError(w); return }
	defer func() { _ = tx.Rollback(context.Background()) }()
	var sessionID, accountID, deviceID string
	err = tx.QueryRow(ctx, `SELECT rs.id::text, rs.account_id::text, rs.device_id::text
		FROM refresh_sessions rs
		JOIN accounts a ON a.id=rs.account_id
		JOIN devices d ON d.id=rs.device_id AND d.account_id=rs.account_id
		WHERE rs.token_hash=$1 AND rs.revoked_at IS NULL AND rs.expires_at > now()
		  AND a.status='active' AND d.revoked_at IS NULL
		FOR UPDATE OF rs`, hash[:]).Scan(&sessionID, &accountID, &deviceID)
	if err != nil {
		writeJSON(w, http.StatusUnauthorized, response{OK: false, Error: "invalid_refresh_token"})
		return
	}
	newToken, newHash, err := newRefreshToken()
	if err != nil { authInternalError(w); return }
	_, err = tx.Exec(ctx, `UPDATE refresh_sessions SET token_hash=$1, expires_at=$2 WHERE id=$3`,
		newHash, time.Now().UTC().Add(refreshTokenLifetime), sessionID)
	if err != nil { authInternalError(w); return }
	if err = tx.Commit(ctx); err != nil { authInternalError(w); return }
	a.writeIssuedTokens(w, accountID, deviceID, sessionID, newToken)
}

func (a api) logout(w http.ResponseWriter, r *http.Request) {
	var input refreshRequest
	if !decodeAuthJSON(w, r, &input) { return }
	if a.db == nil || len(a.tokenKey) < 32 {
		writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "authentication_not_configured"})
		return
	}
	hash := sha256.Sum256([]byte(input.RefreshToken))
	ctx, cancel := context.WithTimeout(r.Context(), 5*time.Second)
	defer cancel()
	tag, err := a.db.Exec(ctx, `UPDATE refresh_sessions SET revoked_at=now()
		WHERE token_hash=$1 AND revoked_at IS NULL`, hash[:])
	if err != nil { authInternalError(w); return }
	if tag.RowsAffected() == 0 {
		writeJSON(w, http.StatusUnauthorized, response{OK: false, Error: "invalid_refresh_token"})
		return
	}
	writeJSON(w, http.StatusOK, response{OK: true, Service: "haychat-auth"})
}

func insertDeviceAndSession(ctx context.Context, tx pgx.Tx, accountID, deviceID, sessionID string, input credentialsRequest, refreshHash []byte) error {
	_, err := tx.Exec(ctx, `INSERT INTO devices(id, account_id, device_name, platform, last_seen_at)
		VALUES($1, $2, $3, $4, now())`, deviceID, accountID, input.DeviceName, input.Platform)
	if err != nil { return err }
	_, err = tx.Exec(ctx, `INSERT INTO refresh_sessions(id, account_id, device_id, token_hash, expires_at)
		VALUES($1, $2, $3, $4, $5)`, sessionID, accountID, deviceID, refreshHash, time.Now().UTC().Add(refreshTokenLifetime))
	return err
}

func (a api) writeIssuedTokens(w http.ResponseWriter, accountID, deviceID, sessionID, refreshToken string) {
	now := time.Now().UTC()
	claims := accessClaims{Subject: accountID, DeviceID: deviceID, Session: sessionID,
		IssuedAt: now.Unix(), Expires: now.Add(accessTokenLifetime).Unix()}
	accessToken, err := signAccessToken(a.tokenKey, claims)
	if err != nil { authInternalError(w); return }
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.Header().Set("Cache-Control", "no-store")
	w.WriteHeader(http.StatusOK)
	_ = json.NewEncoder(w).Encode(authResponse{OK: true, AccountID: accountID, DeviceID: deviceID,
		AccessToken: accessToken, RefreshToken: refreshToken, TokenType: "Bearer", ExpiresIn: int64(accessTokenLifetime.Seconds())})
}

func signAccessToken(key []byte, claims accessClaims) (string, error) {
	header, err := json.Marshal(map[string]string{"alg":"HS256", "typ":"JWT"})
	if err != nil { return "", err }
	payload, err := json.Marshal(claims)
	if err != nil { return "", err }
	enc := base64.RawURLEncoding
	unsigned := enc.EncodeToString(header) + "." + enc.EncodeToString(payload)
	mac := hmac.New(sha256.New, key)
	_, _ = mac.Write([]byte(unsigned))
	return unsigned + "." + enc.EncodeToString(mac.Sum(nil)), nil
}

func newRefreshToken() (string, []byte, error) {
	raw := make([]byte, 32)
	if _, err := rand.Read(raw); err != nil { return "", nil, err }
	token := base64.RawURLEncoding.EncodeToString(raw)
	hash := sha256.Sum256([]byte(token))
	return token, hash[:], nil
}

func newUUID() (string, error) {
	raw := make([]byte, 16)
	if _, err := rand.Read(raw); err != nil { return "", err }
	raw[6] = (raw[6] & 0x0f) | 0x40
	raw[8] = (raw[8] & 0x3f) | 0x80
	encoded := hex.EncodeToString(raw)
	return fmt.Sprintf("%s-%s-%s-%s-%s", encoded[:8], encoded[8:12], encoded[12:16], encoded[16:20], encoded[20:]), nil
}

func validDevice(name, platform string) bool {
	name = strings.TrimSpace(name)
	switch platform {
	case "android", "ios", "web", "desktop":
	default:
		return false
	}
	return len(name) >= 1 && len(name) <= 80
}

func decodeAuthJSON(w http.ResponseWriter, r *http.Request, target any) bool {
	r.Body = http.MaxBytesReader(w, r.Body, maxAuthBodyBytes)
	decoder := json.NewDecoder(r.Body)
	decoder.DisallowUnknownFields()
	if err := decoder.Decode(target); err != nil {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_request"})
		return false
	}
	var extra any
	if err := decoder.Decode(&extra); !errors.Is(err, io.EOF) {
		writeJSON(w, http.StatusBadRequest, response{OK: false, Error: "invalid_request"})
		return false
	}
	return true
}

func authInternalError(w http.ResponseWriter) {
	writeJSON(w, http.StatusInternalServerError, response{OK: false, Error: "internal_error"})
}
