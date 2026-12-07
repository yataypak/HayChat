package main

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestSignAccessToken(t *testing.T) {
	key := []byte(strings.Repeat("k", 32))
	claims := accessClaims{Subject:"account-id", DeviceID:"device-id", Session:"session-id", IssuedAt:100, Expires:200}
	token, err := signAccessToken(key, claims)
	if err != nil { t.Fatal(err) }
	parts := strings.Split(token, ".")
	if len(parts) != 3 { t.Fatalf("expected three JWT segments, got %d", len(parts)) }
	mac := hmac.New(sha256.New, key)
	_, _ = mac.Write([]byte(parts[0] + "." + parts[1]))
	got, err := base64.RawURLEncoding.DecodeString(parts[2])
	if err != nil { t.Fatal(err) }
	if !hmac.Equal(got, mac.Sum(nil)) { t.Fatal("JWT signature did not verify") }
	payload, err := base64.RawURLEncoding.DecodeString(parts[1])
	if err != nil { t.Fatal(err) }
	var decoded accessClaims
	if err := json.Unmarshal(payload, &decoded); err != nil { t.Fatal(err) }
	if decoded != claims { t.Fatalf("claims mismatch: %+v", decoded) }
}

func TestNewUUID(t *testing.T) {
	first, err := newUUID()
	if err != nil { t.Fatal(err) }
	second, err := newUUID()
	if err != nil { t.Fatal(err) }
	if first == second || len(first) != 36 || first[14] != '4' { t.Fatalf("invalid or repeated UUIDs: %q %q", first, second) }
}

func TestValidDevice(t *testing.T) {
	if !validDevice("My Android", "android") { t.Fatal("expected valid Android device") }
	for _, pair := range [][2]string{{"", "android"}, {"phone", "unknown"}, {strings.Repeat("x", 81), "android"}} {
		if validDevice(pair[0], pair[1]) { t.Errorf("unexpected valid device: %#v", pair) }
	}
}

func TestRegisterRequiresDatabaseAndSigningKey(t *testing.T) {
	handler := (api{}).routes()
	body := `{"username":"hay_user","display_name":"Hay User","password":"a-long-enough-password","device_name":"Android","platform":"android"}`
	rec := httptest.NewRecorder()
	req := httptest.NewRequest(http.MethodPost, "/v1/auth/register", strings.NewReader(body))
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusServiceUnavailable { t.Fatalf("status=%d body=%s", rec.Code, rec.Body.String()) }
}

func TestAccessTokenLifetime(t *testing.T) {
	if accessTokenLifetime != 15*time.Minute || refreshTokenLifetime != 30*24*time.Hour {
		t.Fatal("unexpected token lifetime policy")
	}
}
