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
	argonMemory uint32 = 64 * 1024
	argonTime uint32 = 3
	argonThreads uint8 = 2
	argonKeyLen uint32 = 32
	argonSaltLen = 16
)

var ErrWeakPassword = errors.New("password must be 12 to 128 bytes")

func hashPassword(password string) (string, error) {
	if len(password) < 12 || len(password) > 128 { return "", ErrWeakPassword }
	salt := make([]byte, argonSaltLen)
	if _, err := rand.Read(salt); err != nil { return "", errors.New("could not create password hash") }
	hash := argon2.IDKey([]byte(password), salt, argonTime, argonMemory, argonThreads, argonKeyLen)
	encoded := fmt.Sprintf("$argon2id$v=19$m=%d,t=%d,p=%d$%s$%s",
		argonMemory, argonTime, argonThreads,
		base64.RawStdEncoding.EncodeToString(salt),
		base64.RawStdEncoding.EncodeToString(hash))
	return encoded, nil
}

func verifyPassword(encoded, password string) bool {
	parts := strings.Split(encoded, "$")
	if len(parts) != 6 || parts[1] != "argon2id" || parts[2] != "v=19" { return false }
	var memory, iterations uint64
	var threads uint64
	for _, item := range strings.Split(parts[3], ",") {
		kv := strings.SplitN(item, "=", 2)
		if len(kv) != 2 { return false }
		value, err := strconv.ParseUint(kv[1], 10, 32)
		if err != nil { return false }
		switch kv[0] {
		case "m": memory = value
		case "t": iterations = value
		case "p": threads = value
		default: return false
		}
	}
	// Reject attacker-controlled parameters that could cause excessive CPU or
	// memory use if a database row is corrupted or maliciously modified.
	if memory < 8*1024 || memory > 256*1024 || iterations < 1 || iterations > 5 || threads < 1 || threads > 8 { return false }
	salt, err := base64.RawStdEncoding.DecodeString(parts[4])
	if err != nil || len(salt) < 16 || len(salt) > 32 { return false }
	expected, err := base64.RawStdEncoding.DecodeString(parts[5])
	if err != nil || len(expected) < 16 || len(expected) > 64 { return false }
	actual := argon2.IDKey([]byte(password), salt, uint32(iterations), uint32(memory), uint8(threads), uint32(len(expected)))
	return subtle.ConstantTimeCompare(actual, expected) == 1
}
