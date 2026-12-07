package main

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"net/http"
	"strings"
	"time"
)

type authContext struct {
	AccountID string
	DeviceID  string
	SessionID string
}

type authContextKey struct{}

type accountProfileResponse struct {
	OK          bool   `json:"ok"`
	AccountID   string `json:"account_id"`
	Username    string `json:"username"`
	DisplayName string `json:"display_name"`
	DeviceID    string `json:"device_id"`
}

func verifyAccessToken(key []byte, token string, now time.Time) (accessClaims, error) {
	var claims accessClaims
	if len(key) < 32 || len(token) > 4096 {
		return claims, errors.New("invalid token")
	}
	parts := strings.Split(token, ".")
	if len(parts) != 3 {
		return claims, errors.New("invalid token")
	}
	enc := base64.RawURLEncoding
	headerBytes, err := enc.DecodeString(parts[0])
	if err != nil {
		return claims, errors.New("invalid token")
	}
	var header struct {
		Algorithm string `json:"alg"`
		Type      string `json:"typ"`
	}
	if err := json.Unmarshal(headerBytes, &header); err != nil || header.Algorithm != "HS256" || header.Type != "JWT" {
		return claims, errors.New("invalid token")
	}
	signature, err := enc.DecodeString(parts[2])
	if err != nil || len(signature) != sha256.Size {
		return claims, errors.New("invalid token")
	}
	mac := hmac.New(sha256.New, key)
	_, _ = mac.Write([]byte(parts[0] + "." + parts[1]))
	if !hmac.Equal(signature, mac.Sum(nil)) {
		return claims, errors.New("invalid token")
	}
	payload, err := enc.DecodeString(parts[1])
	if err != nil || json.Unmarshal(payload, &claims) != nil {
		return claims, errors.New("invalid token")
	}
	unixNow := now.Unix()
	if claims.Subject == "" || claims.DeviceID == "" || claims.Session == "" ||
		claims.IssuedAt <= 0 || claims.Expires <= claims.IssuedAt ||
		claims.IssuedAt > unixNow+60 || claims.Expires <= unixNow ||
		claims.Expires-claims.IssuedAt > int64(accessTokenLifetime.Seconds()) {
		return accessClaims{}, errors.New("invalid token")
	}
	return claims, nil
}

func (a api) requireAuthentication(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		header := r.Header.Get("Authorization")
		if !strings.HasPrefix(header, "Bearer ") || strings.TrimSpace(strings.TrimPrefix(header, "Bearer ")) == "" {
			writeJSON(w, http.StatusUnauthorized, response{OK: false, Error: "authentication_required"})
			return
		}
		token := strings.TrimSpace(strings.TrimPrefix(header, "Bearer "))
		claims, err := verifyAccessToken(a.tokenKey, token, time.Now())
		if err != nil || a.db == nil {
			writeJSON(w, http.StatusUnauthorized, response{OK: false, Error: "invalid_access_token"})
			return
		}
		ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)
		defer cancel()
		var active bool
		err = a.db.QueryRow(ctx, `SELECT EXISTS (
			SELECT 1
			FROM refresh_sessions rs
			JOIN accounts ac ON ac.id = rs.account_id
			JOIN devices d ON d.id = rs.device_id AND d.account_id = rs.account_id
			WHERE rs.id = $1 AND rs.account_id = $2 AND rs.device_id = $3
			  AND rs.revoked_at IS NULL AND rs.expires_at > now()
			  AND ac.status = 'active' AND d.revoked_at IS NULL
		)`, claims.Session, claims.Subject, claims.DeviceID).Scan(&active)
		if err != nil || !active {
			writeJSON(w, http.StatusUnauthorized, response{OK: false, Error: "session_inactive"})
			return
		}
		ctxValue := authContext{AccountID: claims.Subject, DeviceID: claims.DeviceID, SessionID: claims.Session}
		next.ServeHTTP(w, r.WithContext(context.WithValue(r.Context(), authContextKey{}, ctxValue)))
	})
}

func (a api) me(w http.ResponseWriter, r *http.Request) {
	identity, ok := r.Context().Value(authContextKey{}).(authContext)
	if !ok {
		writeJSON(w, http.StatusUnauthorized, response{OK: false, Error: "authentication_required"})
		return
	}
	ctx, cancel := context.WithTimeout(r.Context(), 3*time.Second)
	defer cancel()
	var username, displayName string
	err := a.db.QueryRow(ctx, `SELECT username, display_name FROM accounts WHERE id=$1 AND status='active'`, identity.AccountID).
		Scan(&username, &displayName)
	if err != nil {
		writeJSON(w, http.StatusUnauthorized, response{OK: false, Error: "account_unavailable"})
		return
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	_ = json.NewEncoder(w).Encode(accountProfileResponse{
		OK: true, AccountID: identity.AccountID, Username: username,
		DisplayName: displayName, DeviceID: identity.DeviceID,
	})
}
