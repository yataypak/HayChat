package auth

import "testing"

func TestNormalizeLoginIdentifier(t *testing.T) {
	tests:=[]struct{input,want string;ok bool}{
		{"+905551112233","+905551112233",true},
		{"  USER@Example.COM ","user@example.com",true},
		{"HayChat_User","haychat_user",true},
		{"ab","",false},
		{"not an identifier","",false},
		{"bad@","",false},
	}
	for _,tc:=range tests{
		got,ok:=normalizeLoginIdentifier(tc.input)
		if got!=tc.want||ok!=tc.ok{t.Errorf("normalizeLoginIdentifier(%q)=(%q,%v), want (%q,%v)",tc.input,got,ok,tc.want,tc.ok)}
	}
}

func TestLoginRateHashesAreScoped(t *testing.T) {
	s:=&Service{accessSecret:[]byte("0123456789abcdef0123456789abcdef")}
	a1,b1:=s.loginRateHashes("user@example.com","192.0.2.1")
	a2,b2:=s.loginRateHashes("user@example.com","192.0.2.2")
	a3,_:=s.loginRateHashes("other@example.com","192.0.2.1")
	if string(a1)!=string(a2)||string(b1)==string(b2)||string(a1)==string(a3){t.Fatal("login throttle hashes are not properly scoped")}
}
