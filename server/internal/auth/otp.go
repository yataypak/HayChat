// Package auth contains security primitives for HayChat authentication flows.
package auth

import (
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"errors"
	"fmt"
	"io"
	"math/big"
	"regexp"
	"strings"
)

const (
	OTPCodeDigits = 6
	MinimumHMACKeyBytes = 32
)

var e164Pattern = regexp.MustCompile(`^\+[1-9][0-9]{7,14}$`)

// GenerateOTP creates a cryptographically random, zero-padded six-digit code.
// The reader parameter exists to make deterministic testing possible; production
// callers should pass crypto/rand.Reader.
func GenerateOTP(reader io.Reader) (string, error) {
	if reader == nil {
		reader = rand.Reader
	}
	n, err := rand.Int(reader, big.NewInt(1_000_000))
	if err != nil {
		return "", fmt.Errorf("generate OTP: %w", err)
	}
	return fmt.Sprintf("%06d", n.Int64()), nil
}

// ValidE164 accepts normalized international phone numbers only.
func ValidE164(phone string) bool {
	return e164Pattern.MatchString(strings.TrimSpace(phone))
}

// OTPDigest binds the code to its challenge, phone number and purpose.
// The HMAC key must be a dedicated server secret of at least 32 bytes.
func OTPDigest(key []byte, challengeID, phone, purpose, code string) ([]byte, error) {
	if len(key) < MinimumHMACKeyBytes {
		return nil, errors.New("OTP HMAC key must contain at least 32 bytes")
	}
	if strings.TrimSpace(challengeID) == "" || !ValidE164(phone) {
		return nil, errors.New("invalid OTP challenge context")
	}
	if purpose != "signup" && purpose != "login" && purpose != "change_phone" {
		return nil, errors.New("invalid OTP purpose")
	}
	if len(code) != OTPCodeDigits {
		return nil, errors.New("OTP must contain exactly six digits")
	}
	for _, r := range code {
		if r < '0' || r > '9' {
			return nil, errors.New("OTP must contain only digits")
		}
	}

	mac := hmac.New(sha256.New, key)
	_, _ = fmt.Fprintf(mac, "%s\x00%s\x00%s\x00%s", challengeID, phone, purpose, code)
	return mac.Sum(nil), nil
}

// VerifyOTPDigest compares a supplied code against the stored keyed digest.
// It returns false for malformed inputs and uses constant-time comparison.
func VerifyOTPDigest(key []byte, challengeID, phone, purpose, code string, expected []byte) bool {
	if len(expected) != sha256.Size {
		return false
	}
	actual, err := OTPDigest(key, challengeID, phone, purpose, code)
	if err != nil {
		return false
	}
	return subtle.ConstantTimeCompare(actual, expected) == 1
}
