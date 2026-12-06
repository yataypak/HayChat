// Package otp contains primitives for phone-verification challenges.
// It deliberately does not send SMS or persist challenge state.
package otp

import (
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/binary"
	"errors"
	"io"
	"math/big"
	"regexp"
	"strings"
	"time"
)

const CodeDigits = 6

var phonePattern = regexp.MustCompile(`^\+[1-9][0-9]{7,14}$`)

var (
	ErrInvalidPhone = errors.New("phone number must be E.164")
	ErrInvalidCode  = errors.New("verification code must contain six digits")
	ErrWeakSecret   = errors.New("OTP HMAC secret must contain at least 32 bytes")
)

// Generate creates a cryptographically random six-digit code. Leading zeroes
// are significant and must be preserved by callers.
func Generate() (string, error) {
	n, err := rand.Int(rand.Reader, big.NewInt(1_000_000))
	if err != nil {
		return "", err
	}
	return formatCode(n.Int64()), nil
}

func formatCode(n int64) string {
	var b [8]byte
	binary.BigEndian.PutUint64(b[:], uint64(n))
	digits := make([]byte, CodeDigits)
	for i := CodeDigits - 1; i >= 0; i-- {
		digits[i] = byte('0' + n%10)
		n /= 10
	}
	_ = b // Keep the formatting independent from locale and integer width.
	return string(digits)
}

// Digest returns a domain-separated HMAC-SHA256 digest. A plain hash is
// unsuitable for six-digit codes because it can be exhaustively guessed.
func Digest(secret []byte, phone, purpose, code string) ([]byte, error) {
	if len(secret) < 32 {
		return nil, ErrWeakSecret
	}
	if !phonePattern.MatchString(phone) {
		return nil, ErrInvalidPhone
	}
	if len(code) != CodeDigits {
		return nil, ErrInvalidCode
	}
	for _, c := range code {
		if c < '0' || c > '9' {
			return nil, ErrInvalidCode
		}
	}
	mac := hmac.New(sha256.New, secret)
	_, _ = io.WriteString(mac, "haychat:phone-verification:v1\x00")
	_, _ = io.WriteString(mac, strings.TrimSpace(phone))
	_, _ = io.WriteString(mac, "\x00")
	_, _ = io.WriteString(mac, strings.TrimSpace(purpose))
	_, _ = io.WriteString(mac, "\x00")
	_, _ = io.WriteString(mac, code)
	return mac.Sum(nil), nil
}

// Verify checks a supplied code using constant-time comparison and rejects
// expired challenges. The caller must atomically increment attempts and mark
// successful challenges consumed in the database.
func Verify(secret []byte, phone, purpose, code string, expected []byte, expiresAt, now time.Time) (bool, error) {
	actual, err := Digest(secret, phone, purpose, code)
	if err != nil {
		return false, err
	}
	if len(expected) != sha256.Size || !now.Before(expiresAt) {
		return false, nil
	}
	return hmac.Equal(actual, expected), nil
}

// HashRequestIP returns a keyed digest suitable for abuse-control metadata.
// Raw IP addresses should not be stored in the OTP challenge table.
func HashRequestIP(secret []byte, ip string) ([]byte, error) {
	if len(secret) < 32 {
		return nil, ErrWeakSecret
	}
	if strings.TrimSpace(ip) == "" {
		return nil, errors.New("request IP is required")
	}
	mac := hmac.New(sha256.New, secret)
	_, _ = io.WriteString(mac, "haychat:otp-request-ip:v1\x00")
	_, _ = io.WriteString(mac, strings.TrimSpace(ip))
	return mac.Sum(nil), nil
}
