package sms

import (
	"context"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"
)

func TestTwilioSendsAuthenticatedForm(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost { t.Fatalf("method=%s", r.Method) }
		user, pass, ok := r.BasicAuth()
		if !ok || user != "AC123" || pass != "secret" { t.Fatal("missing provider authentication") }
		if err := r.ParseForm(); err != nil { t.Fatal(err) }
		if r.Form.Get("To") != "+905551112233" || r.Form.Get("From") != "+15005550006" { t.Fatal("wrong recipient or sender") }
		if !strings.Contains(r.Form.Get("Body"), "123456") { t.Fatal("verification code missing") }
		w.WriteHeader(http.StatusCreated)
	}))
	defer server.Close()
	provider := Twilio{AccountSID:"AC123", AuthToken:"secret", From:"+15005550006", BaseURL:server.URL, Client:server.Client()}
	if err := provider.SendVerification(context.Background(), "+905551112233", "123456"); err != nil { t.Fatal(err) }
}

func TestTwilioRejectsBadConfigAndInput(t *testing.T) {
	if err := (Twilio{}).SendVerification(context.Background(), "+905551112233", "123456"); err != ErrNotConfigured { t.Fatalf("err=%v", err) }
	p := Twilio{AccountSID:"AC123",AuthToken:"secret",From:"+15005550006"}
	if err := p.SendVerification(context.Background(), "5551112233", "123456"); err == nil { t.Fatal("invalid phone accepted") }
	if err := p.SendVerification(context.Background(), "+905551112233", "12x456"); err == nil { t.Fatal("invalid code accepted") }
}

func TestTwilioDoesNotReturnProviderBody(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusUnauthorized)
		_, _ = w.Write([]byte(url.QueryEscape("sensitive-provider-detail")))
	}))
	defer server.Close()
	p := Twilio{AccountSID:"AC123",AuthToken:"bad",From:"+15005550006",BaseURL:server.URL,Client:server.Client()}
	err := p.SendVerification(context.Background(), "+905551112233", "123456")
	if err == nil || strings.Contains(err.Error(), "sensitive-provider-detail") { t.Fatalf("unsafe error: %v", err) }
}
