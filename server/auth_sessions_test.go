package main

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestSessionEndpointsRequireAuthentication(t *testing.T) {
	handler := (api{tokenKey: []byte(strings.Repeat("k", 32))}).routes()
	for _, path := range []string{"/v1/auth/sessions", "/v1/auth/sessions/revoke"} {
		t.Run(path, func(t *testing.T) {
			method := http.MethodGet
			if strings.HasSuffix(path, "/revoke") {
				method = http.MethodPost
			}
			req := httptest.NewRequest(method, path, strings.NewReader(`{"all_others":true}`))
			rec := httptest.NewRecorder()
			handler.ServeHTTP(rec, req)
			if rec.Code != http.StatusUnauthorized {
				t.Fatalf("status=%d body=%s", rec.Code, rec.Body.String())
			}
		})
	}
}

func TestSessionEndpointsRejectWrongMethods(t *testing.T) {
	handler := (api{}).routes()
	for path, method := range map[string]string{
		"/v1/auth/sessions": http.MethodPost,
		"/v1/auth/sessions/revoke": http.MethodGet,
	} {
		req := httptest.NewRequest(method, path, nil)
		rec := httptest.NewRecorder()
		handler.ServeHTTP(rec, req)
		if rec.Code != http.StatusMethodNotAllowed {
			t.Fatalf("%s status=%d body=%s", path, rec.Code, rec.Body.String())
		}
	}
}
