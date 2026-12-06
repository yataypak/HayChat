package auth

import (
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"strings"
	"time"
)

const accessLifetime = 15 * time.Minute

type Claims struct {
	Subject string `json:"sub"`
	DeviceID string `json:"did"`
	SessionID string `json:"sid"`
	Issuer string `json:"iss"`
	IssuedAt int64 `json:"iat"`
	ExpiresAt int64 `json:"exp"`
}

func signAccess(secret []byte, accountID, deviceID, sessionID string, now time.Time) (string, time.Time, error) {
	expires := now.Add(accessLifetime)
	claims := Claims{Subject:accountID, DeviceID:deviceID, SessionID:sessionID, Issuer:"haychat", IssuedAt:now.Unix(), ExpiresAt:expires.Unix()}
	payload, err := json.Marshal(claims)
	if err != nil { return "", time.Time{}, errors.New("could not create access token") }
	header := base64.RawURLEncoding.EncodeToString([]byte(`{"alg":"HS256","typ":"JWT"}`))
	body := base64.RawURLEncoding.EncodeToString(payload)
	unsigned := header + "." + body
	mac := hmac.New(sha256.New, secret)
	_, _ = mac.Write([]byte(unsigned))
	token := unsigned + "." + base64.RawURLEncoding.EncodeToString(mac.Sum(nil))
	return token, expires, nil
}

func parseAccess(secret []byte, token string, now time.Time) (Claims, error) {
	var claims Claims
	parts := strings.Split(token, ".")
	if len(parts) != 3 || len(token) > 4096 { return claims, errors.New("invalid access token") }
	header, err := base64.RawURLEncoding.DecodeString(parts[0])
	if err != nil || string(header) != `{"alg":"HS256","typ":"JWT"}` { return claims, errors.New("invalid access token") }
	signature, err := base64.RawURLEncoding.DecodeString(parts[2])
	if err != nil { return claims, errors.New("invalid access token") }
	mac := hmac.New(sha256.New, secret)
	_, _ = mac.Write([]byte(parts[0] + "." + parts[1]))
	if !hmac.Equal(signature, mac.Sum(nil)) { return claims, errors.New("invalid access token") }
	payload, err := base64.RawURLEncoding.DecodeString(parts[1])
	if err != nil || json.Unmarshal(payload, &claims) != nil { return claims, errors.New("invalid access token") }
	if claims.Issuer != "haychat" || claims.Subject == "" || claims.DeviceID == "" || claims.SessionID == "" ||
		claims.IssuedAt > now.Add(time.Minute).Unix() || claims.ExpiresAt <= now.Unix() ||
		claims.ExpiresAt-claims.IssuedAt > int64(accessLifetime.Seconds()) {
		return Claims{}, errors.New("expired or invalid access token")
	}
	return claims, nil
}

func newRefreshToken() (string, []byte, error) {
	raw := make([]byte, 32)
	if _, err := rand.Read(raw); err != nil { return "", nil, errors.New("could not create refresh token") }
	token := base64.RawURLEncoding.EncodeToString(raw)
	hash := sha256.Sum256([]byte(token))
	return token, hash[:], nil
}

func hashRefreshToken(token string) []byte {
	hash := sha256.Sum256([]byte(token))
	return hash[:]
}
