package auth

import "testing"

func TestPasswordHashAndVerify(t *testing.T) {
	hash,err:=hashPassword("a-strong-password-123")
	if err!=nil{t.Fatal(err)}
	if !verifyPassword(hash,"a-strong-password-123"){t.Fatal("correct password rejected")}
	if verifyPassword(hash,"wrong-password-123"){t.Fatal("wrong password accepted")}
	if hash=="a-strong-password-123"{t.Fatal("password stored in plaintext")}
}

func TestPasswordPolicy(t *testing.T) {
	if _,err:=hashPassword("short");err==nil{t.Fatal("short password accepted")}
	if _,err:=hashPassword(string(make([]byte,129)));err==nil{t.Fatal("oversized password accepted")}
}
