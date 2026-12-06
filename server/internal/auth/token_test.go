package auth

import (
	"bytes"
	"testing"
	"time"
)

func TestAccessTokenRoundTripAndTamper(t *testing.T) {
	secret:=bytes.Repeat([]byte{4},32)
	now:=time.Date(2026,12,6,12,0,0,0,time.UTC)
	token,_,err:=signAccess(secret,"account-1","device-1","session-1",now)
	if err!=nil{t.Fatal(err)}
	claims,err:=parseAccess(secret,token,now)
	if err!=nil{t.Fatal(err)}
	if claims.Subject!="account-1"||claims.DeviceID!="device-1"{t.Fatalf("claims=%+v",claims)}
	if _,err=parseAccess(secret,token+"x",now);err==nil{t.Fatal("tampered token accepted")}
	if _,err=parseAccess(secret,token,now.Add(16*time.Minute));err==nil{t.Fatal("expired token accepted")}
}
