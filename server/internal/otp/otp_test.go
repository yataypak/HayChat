package otp

import (
	"bytes"
	"testing"
	"time"
)

func TestGenerateProducesSixDigits(t *testing.T) {
	for i := 0; i < 100; i++ {
		code, err := Generate()
		if err != nil { t.Fatal(err) }
		if len(code) != CodeDigits { t.Fatalf("length=%d", len(code)) }
		for _, c := range code {
			if c < '0' || c > '9' { t.Fatalf("non-digit code %q", code) }
		}
	}
}

func TestDigestIsBoundToPhonePurposeAndSecret(t *testing.T) {
	secret := bytes.Repeat([]byte{7}, 32)
	digest, err := Digest(secret, "+905551112233", "signup", "012345")
	if err != nil { t.Fatal(err) }
	same, _ := Digest(secret, "+905551112233", "signup", "012345")
	otherPhone, _ := Digest(secret, "+905551112234", "signup", "012345")
	otherPurpose, _ := Digest(secret, "+905551112233", "login", "012345")
	otherSecret, _ := Digest(bytes.Repeat([]byte{8}, 32), "+905551112233", "signup", "012345")
	if !bytes.Equal(digest, same) { t.Fatal("same input must produce same digest") }
	if bytes.Equal(digest, otherPhone) || bytes.Equal(digest, otherPurpose) || bytes.Equal(digest, otherSecret) {
		t.Fatal("digest must be bound to phone, purpose and secret")
	}
}

func TestVerifyExpiryAndCode(t *testing.T) {
	secret := bytes.Repeat([]byte{9}, 32)
	now := time.Date(2026, 12, 6, 12, 0, 0, 0, time.UTC)
	digest, err := Digest(secret, "+905551112233", "signup", "123456")
	if err != nil { t.Fatal(err) }
	ok, err := Verify(secret, "+905551112233", "signup", "123456", digest, now.Add(time.Minute), now)
	if err != nil || !ok { t.Fatalf("valid code: ok=%v err=%v", ok, err) }
	ok, err = Verify(secret, "+905551112233", "signup", "123457", digest, now.Add(time.Minute), now)
	if err != nil || ok { t.Fatalf("wrong code accepted: ok=%v err=%v", ok, err) }
	ok, err = Verify(secret, "+905551112233", "signup", "123456", digest, now, now)
	if err != nil || ok { t.Fatalf("expired code accepted: ok=%v err=%v", ok, err) }
}

func TestDigestRejectsInvalidInputs(t *testing.T) {
	secret := bytes.Repeat([]byte{1}, 32)
	if _, err := Digest(secret, "5551112233", "signup", "123456"); err == nil { t.Fatal("expected E.164 validation") }
	if _, err := Digest(secret, "+905551112233", "signup", "12x456"); err == nil { t.Fatal("expected code validation") }
	if _, err := Digest([]byte("short"), "+905551112233", "signup", "123456"); err == nil { t.Fatal("expected weak-secret rejection") }
}

func TestHashRequestIPIsKeyed(t *testing.T) {
	ip := "203.0.113.7"
	a, err := HashRequestIP(bytes.Repeat([]byte{1}, 32), ip)
	if err != nil { t.Fatal(err) }
	b, err := HashRequestIP(bytes.Repeat([]byte{2}, 32), ip)
	if err != nil { t.Fatal(err) }
	if bytes.Equal(a, b) { t.Fatal("different secrets must produce different IP digests") }
}
