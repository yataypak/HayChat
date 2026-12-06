package sms

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"
)

var ErrNotConfigured = errors.New("SMS provider is not configured")

// Twilio sends SMS through the Twilio Messages REST API.
type Twilio struct {
	AccountSID string
	AuthToken  string
	From       string
	Client     *http.Client
	BaseURL    string
}

func (t Twilio) SendVerification(ctx context.Context, phone, code string) error {
	if strings.TrimSpace(t.AccountSID) == "" || strings.TrimSpace(t.AuthToken) == "" || strings.TrimSpace(t.From) == "" {
		return ErrNotConfigured
	}
	if !validE164(phone) || len(code) != 6 {
		return errors.New("invalid verification message")
	}
	for _, c := range code {
		if c < '0' || c > '9' { return errors.New("invalid verification message") }
	}
	base := strings.TrimRight(strings.TrimSpace(t.BaseURL), "/")
	if base == "" { base = "https://api.twilio.com" }
	endpoint := base + "/2010-04-01/Accounts/" + url.PathEscape(t.AccountSID) + "/Messages.json"
	form := url.Values{}
	form.Set("To", phone)
	form.Set("From", t.From)
	form.Set("Body", "HayChat doğrulama kodunuz: "+code+". Kod 5 dakika geçerlidir. Kimseyle paylaşmayın.")
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, strings.NewReader(form.Encode()))
	if err != nil { return errors.New("could not create SMS request") }
	req.SetBasicAuth(t.AccountSID, t.AuthToken)
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	client := t.Client
	if client == nil { client = &http.Client{Timeout: 8 * time.Second} }
	resp, err := client.Do(req)
	if err != nil { return errors.New("SMS provider request failed") }
	defer resp.Body.Close()
	// Read a bounded response and only inspect the status code. Provider error
	// payloads can contain personal data and are deliberately not returned.
	_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, 4096))
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return fmt.Errorf("SMS provider rejected request (HTTP %d)", resp.StatusCode)
	}
	return nil
}

func validE164(phone string) bool {
	if len(phone) < 9 || len(phone) > 16 || phone[0] != '+' || phone[1] < '1' || phone[1] > '9' { return false }
	for _, c := range phone[1:] { if c < '0' || c > '9' { return false } }
	return true
}

// Keep a compile-time reference to the API response shape in case the adapter
// later adds provider message-ID telemetry without retaining response bodies.
var _ = json.Valid
