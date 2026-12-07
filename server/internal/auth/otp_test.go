package auth

import (
	"bytes"
	"testing"
)

func TestGenerateOTPIsSixDigits(t *testing.T) {
	// A deterministic reader keeps this test independent of wall-clock state.
	code, err := GenerateOTP(bytes.NewReader([]byte{0, 0, 0, 1}))
	if err != nil {
		t.Fatal(err)
	}
	if len(code) != OTPCodeDigits {
		t.Fatalf("code length = %d, want %d", len(code), OTPCodeDigits)
	}
	for _, r := range code {
		if r < '0' || r > '9' {
			t.Fatalf("non-digit in OTP %q", code)
		}
	}
}

func TestOTPDigestIsBoundToChallengeContext(t *testing.T) {
	key := bytes.Repeat([]byte{0x42}, MinimumHMACKeyBytes)
	digest, err := OTPDigest(key, "challenge-1", "+905551112233", "signup", "012345")
	if err != nil {
		t.Fatal(err)
	}
	if !VerifyOTPDigest(key, "challenge-1", "+905551112233", "signup", "012345", digest) {
		t.Fatal("expected matching OTP to verify")
	}
	if VerifyOTPDigest(key, "challenge-2", "+905551112233", "signup", "012345", digest) {
		t.Fatal("digest must be bound to challenge ID")
	}
	if VerifyOTPDigest(key, "challenge-1", "+905551112233", "login", "012345", digest) {
		t.Fatal("digest must be bound to purpose")
	}
	if VerifyOTPDigest(key, "challenge-1", "+905551112233", "signup", "012346", digest) {
		t.Fatal("wrong code must not verify")
	}
}

func TestOTPDigestRejectsWeakKeyAndMalformedInput(t *testing.T) {
	if _, err := OTPDigest([]byte("weak"), "id", "+905551112233", "signup", "123456"); err == nil {
		t.Fatal("expected weak key rejection")
	}
	if _, err := OTPDigest(bytes.Repeat([]byte{1}, 32), "id", "5551112233", "signup", "123456"); err == nil {
		t.Fatal("expected invalid phone rejection")
	}
	if _, err := OTPDigest(bytes.Repeat([]byte{1}, 32), "id", "+905551112233", "signup", "12a456"); err == nil {
		t.Fatal("expected non-digit OTP rejection")
	}
}

func TestValidE164(t *testing.T) {
	for _, phone := range []string{"+905551112233", "+12025550123"} {
		if !ValidE164(phone) {
			t.Errorf("ValidE164(%q) = false", phone)
		}
	}
	for _, phone := range []string{"05551112233", "+0123456789", "+123", "+90555 111 22 33"} {
		if ValidE164(phone) {
			t.Errorf("ValidE164(%q) = true", phone)
		}
	}
}
