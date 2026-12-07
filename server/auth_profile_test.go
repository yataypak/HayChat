package main

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestAccountProfileRequiresAuthentication(t *testing.T) {
	handler := (api{tokenKey: []byte(strings.Repeat("k", 32))}).routes()
	for name, authorization := range map[string]string{
		"missing": "",
		"wrong scheme": "Basic abc",
		"empty bearer": "Bearer ",
		"malformed bearer": "Bearer not-a-jwt",
	} {
		t.Run(name, func(t *testing.T) {
			req := httptest.NewRequest(http.MethodGet, "/v1/auth/me", nil)
			if authorization != "" {
				req.Header.Set("Authorization", authorization)
			}
			rec := httptest.NewRecorder()
			handler.ServeHTTP(rec, req)
			if rec.Code != http.StatusUnauthorized {
				t.Fatalf("status=%d body=%s", rec.Code, rec.Body.String())
			}
		})
	}
}

func TestAccountProfileRejectsWrongMethod(t *testing.T) {
	handler := (api{}).routes()
	req := httptest.NewRequest(http.MethodPost, "/v1/auth/me", nil)
	req.Header.Set("Authorization", "Bearer invalid")
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusMethodNotAllowed {
		t.Fatalf("status=%d body=%s", rec.Code, rec.Body.String())
	}
}
