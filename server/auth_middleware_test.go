package main

import (
	"strings"
	"testing"
	"time"
)

func TestVerifyAccessToken(t *testing.T) {
	key := []byte(strings.Repeat("s", 32))
	now := time.Unix(1_800_000_000, 0)
	claims := accessClaims{
		Subject: "account-1", DeviceID: "device-1", Session: "session-1",
		IssuedAt: now.Add(-time.Minute).Unix(),
		Expires: now.Add(accessTokenLifetime - time.Minute).Unix(),
	}
	token, err := signAccessToken(key, claims)
	if err != nil {
		t.Fatal(err)
	}
	got, err := verifyAccessToken(key, token, now)
	if err != nil {
		t.Fatalf("valid token rejected: %v", err)
	}
	if got != claims {
		t.Fatalf("claims mismatch: got %+v want %+v", got, claims)
	}
}

func TestVerifyAccessTokenRejectsInvalidTokens(t *testing.T) {
	key := []byte(strings.Repeat("s", 32))
	now := time.Unix(1_800_000_000, 0)
	validClaims := accessClaims{
		Subject: "account-1", DeviceID: "device-1", Session: "session-1",
		IssuedAt: now.Add(-time.Minute).Unix(),
		Expires: now.Add(accessTokenLifetime - time.Minute).Unix(),
	}
	valid, err := signAccessToken(key, validClaims)
	if err != nil {
		t.Fatal(err)
	}
	parts := strings.Split(valid, ".")
	tampered := parts[0] + "." + parts[1] + "." + strings.Repeat("A", 43)
	expiredClaims := validClaims
	expiredClaims.Expires = now.Add(-time.Second).Unix()
	expired, err := signAccessToken(key, expiredClaims)
	if err != nil {
		t.Fatal(err)
	}
	futureClaims := validClaims
	futureClaims.IssuedAt = now.Add(2 * time.Minute).Unix()
	futureClaims.Expires = now.Add(3 * time.Minute).Unix()
	future, err := signAccessToken(key, futureClaims)
	if err != nil {
		t.Fatal(err)
	}
	tooLongClaims := validClaims
	tooLongClaims.Expires = tooLongClaims.IssuedAt + int64((accessTokenLifetime + time.Second).Seconds())
	tooLong, err := signAccessToken(key, tooLongClaims)
	if err != nil {
		t.Fatal(err)
	}
	for name, token := range map[string]string{
		"tampered signature": tampered,
		"expired": expired,
		"future issued": future,
		"overlong lifetime": tooLong,
		"malformed": "not.a.jwt",
		"oversized": strings.Repeat("x", 4097),
	} {
		t.Run(name, func(t *testing.T) {
			if _, err := verifyAccessToken(key, token, now); err == nil {
				t.Fatal("expected token rejection")
			}
		})
	}
}

func TestVerifyAccessTokenRejectsShortSigningKey(t *testing.T) {
	if _, err := verifyAccessToken([]byte("short"), "a.b.c", time.Now()); err == nil {
		t.Fatal("expected short key rejection")
	}
}
