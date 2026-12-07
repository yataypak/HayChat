package auth

import (
	"strings"
	"testing"
)

func TestHashPasswordAndVerify(t *testing.T) {
	hash, err := HashPassword("correct horse battery staple")
	if err != nil {
		t.Fatal(err)
	}
	if !strings.HasPrefix(hash, "$haychat-argon2id$v=19$") {
		t.Fatalf("unexpected hash format: %q", hash)
	}
	if !VerifyPassword("correct horse battery staple", hash) {
		t.Fatal("expected password to verify")
	}
	if VerifyPassword("incorrect horse battery staple", hash) {
		t.Fatal("unexpected password verification")
	}
}

func TestHashPasswordUsesUniqueSalt(t *testing.T) {
	first, err := HashPassword("correct horse battery staple")
	if err != nil {
		t.Fatal(err)
	}
	second, err := HashPassword("correct horse battery staple")
	if err != nil {
		t.Fatal(err)
	}
	if first == second {
		t.Fatal("password hashes must use independent random salts")
	}
}

func TestPasswordHashRejectsMalformedOrExpensiveParameters(t *testing.T) {
	for _, hash := range []string{
		"",
		"plaintext",
		"$haychat-argon2id$v=19$m=999999999,t=3,p=2$YWJj$YWJj",
		"$haychat-argon2id$v=19$m=65536,t=3,p=2$bad$bad",
	} {
		if VerifyPassword("correct horse battery staple", hash) {
			t.Errorf("malformed hash unexpectedly verified: %q", hash)
		}
	}
	if _, err := HashPassword("short"); err != ErrPasswordTooShort {
		t.Fatalf("short password error = %v", err)
	}
	if _, err := HashPassword(strings.Repeat("x", maxPasswordBytes+1)); err != ErrPasswordTooLong {
		t.Fatalf("long password error = %v", err)
	}
}
