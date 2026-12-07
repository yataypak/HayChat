package auth

import (
	"crypto/rand"
	"crypto/subtle"
	"encoding/base64"
	"errors"
	"fmt"
	"strconv"
	"strings"

	"golang.org/x/crypto/argon2"
)

const (
	passwordSaltBytes = 16
	passwordKeyBytes  = 32
	passwordMemoryKiB = 64 * 1024
	passwordTime      = 3
	passwordThreads   = 2
	minPasswordBytes  = 12
	maxPasswordBytes  = 1024
)

var (
	ErrPasswordTooShort = errors.New("password must contain at least 12 bytes")
	ErrPasswordTooLong  = errors.New("password must not exceed 1024 bytes")
)

// HashPassword uses Argon2id with parameters suitable for interactive login.
// The encoded value contains its parameters, salt and derived key; callers
// must store only this encoded string and never the original password.
func HashPassword(password string) (string, error) {
	if len(password) < minPasswordBytes {
		return "", ErrPasswordTooShort
	}
	if len(password) > maxPasswordBytes {
		return "", ErrPasswordTooLong
	}

	salt := make([]byte, passwordSaltBytes)
	if _, err := rand.Read(salt); err != nil {
		return "", fmt.Errorf("generate password salt: %w", err)
	}
	key := argon2.IDKey([]byte(password), salt, passwordTime, passwordMemoryKiB, passwordThreads, passwordKeyBytes)
	enc := base64.RawStdEncoding
	return fmt.Sprintf("$haychat-argon2id$v=19$m=%d,t=%d,p=%d$%s$%s",
		passwordMemoryKiB, passwordTime, passwordThreads,
		enc.EncodeToString(salt), enc.EncodeToString(key)), nil
}

// VerifyPassword verifies an encoded Argon2id password hash. It rejects
// unknown formats and unsafe resource parameters before invoking Argon2.
func VerifyPassword(password, encoded string) bool {
	if len(password) < minPasswordBytes || len(password) > maxPasswordBytes {
		return false
	}
	parts := strings.Split(encoded, "$")
	if len(parts) != 6 || parts[1] != "haychat-argon2id" || parts[2] != "v=19" {
		return false
	}
	var memory uint32
	var iterations uint32
	var threads uint8
	for _, field := range strings.Split(parts[3], ",") {
		pair := strings.SplitN(field, "=", 2)
		if len(pair) != 2 {
			return false
		}
		n, err := strconv.ParseUint(pair[1], 10, 32)
		if err != nil {
			return false
		}
		switch pair[0] {
		case "m":
			memory = uint32(n)
		case "t":
			iterations = uint32(n)
		case "p":
			if n > 255 {
				return false
			}
			threads = uint8(n)
		default:
			return false
		}
	}
	// Bound attacker-controlled parameters to avoid CPU/memory exhaustion
	// if a database row is corrupted or replaced with an untrusted hash.
	if memory < 8*1024 || memory > 128*1024 || iterations < 1 || iterations > 6 || threads < 1 || threads > 4 {
		return false
	}
	enc := base64.RawStdEncoding
	salt, err := enc.DecodeString(parts[4])
	if err != nil || len(salt) != passwordSaltBytes {
		return false
	}
	expected, err := enc.DecodeString(parts[5])
	if err != nil || len(expected) != passwordKeyBytes {
		return false
	}
	actual := argon2.IDKey([]byte(password), salt, iterations, memory, threads, uint32(len(expected)))
	return subtle.ConstantTimeCompare(actual, expected) == 1
}
