package main
import("context";"encoding/json";"net/http";"net/http/httptest";"strings";"testing";"time")
func TestHealthEndpoint(t *testing.T){
 h:=(api{version:"test"}).routes(); rec:=httptest.NewRecorder(); h.ServeHTTP(rec,httptest.NewRequest(http.MethodGet,"/healthz",nil))
 if rec.Code!=http.StatusOK { t.Fatalf("status=%d",rec.Code) }; if rec.Header().Get("X-Content-Type-Options")!="nosniff" { t.Fatal("missing security header") }
 var body response; if err:=json.Unmarshal(rec.Body.Bytes(),&body); err!=nil { t.Fatal(err) }; if !body.OK||body.Service!="haychat-api"||body.Version!="test" { t.Fatalf("unexpected response: %+v",body) }
}
func TestReadinessWithoutDatabase(t *testing.T){
 h:=(api{version:"test"}).routes(); rec:=httptest.NewRecorder(); h.ServeHTTP(rec,httptest.NewRequest(http.MethodGet,"/readyz",nil))
 if rec.Code!=http.StatusServiceUnavailable { t.Fatalf("status=%d",rec.Code) }; var body response; if err:=json.Unmarshal(rec.Body.Bytes(),&body); err!=nil { t.Fatal(err) }; if body.Error!="database_not_configured" { t.Fatalf("error=%q",body.Error) }
}
func TestOpenDatabaseRequiresURL(t *testing.T){
 ctx,cancel:=context.WithTimeout(context.Background(),time.Second); defer cancel()
 if _,err:=openDatabase(ctx," "); err==nil { t.Fatal("expected missing DATABASE_URL to fail") }
}
func TestMethodNotAllowed(t *testing.T){
 h:=(api{version:"test"}).routes(); rec:=httptest.NewRecorder(); h.ServeHTTP(rec,httptest.NewRequest(http.MethodPost,"/healthz",nil))
 if rec.Code!=http.StatusMethodNotAllowed { t.Fatalf("status=%d",rec.Code) }; if rec.Header().Get("Allow")!=http.MethodGet { t.Fatalf("Allow=%q",rec.Header().Get("Allow")) }
}
func TestUnknownRoute(t *testing.T){
 h:=(api{version:"test"}).routes(); rec:=httptest.NewRecorder(); h.ServeHTTP(rec,httptest.NewRequest(http.MethodGet,"/v1/unknown",nil))
 if rec.Code!=http.StatusNotFound { t.Fatalf("status=%d",rec.Code) }
}

func TestPhoneVerificationEndpointsRequireConfiguration(t *testing.T) {
	h := (api{version:"test"}).routes()
	for _, path := range []string{"/v1/auth/phone/request", "/v1/auth/phone/verify"} {
		rec := httptest.NewRecorder()
		req := httptest.NewRequest(http.MethodPost, path, strings.NewReader(`{"phone":"+905551112233","purpose":"signup","code":"123456"}`))
		h.ServeHTTP(rec, req)
		if rec.Code != http.StatusServiceUnavailable { t.Fatalf("%s status=%d", path, rec.Code) }
		var body response
		if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil { t.Fatal(err) }
		if body.Error != "verification_unavailable" { t.Fatalf("%s error=%q", path, body.Error) }
	}
}

func TestPhoneVerificationMethodMustBePost(t *testing.T) {
	h := (api{version:"test"}).routes()
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/v1/auth/phone/request", nil))
	if rec.Code != http.StatusMethodNotAllowed { t.Fatalf("status=%d", rec.Code) }
	if rec.Header().Get("Allow") != http.MethodPost { t.Fatalf("Allow=%q", rec.Header().Get("Allow")) }
}

func TestAuthenticationAndDeviceEndpointsRequireConfiguration(t *testing.T) {
	h := (api{version:"test"}).routes()
	requests := []struct{method,path,body string}{
		{http.MethodPost,"/v1/auth/register",`{}`},
		{http.MethodPost,"/v1/auth/login",`{}`},
		{http.MethodPost,"/v1/auth/refresh",`{}`},
		{http.MethodPost,"/v1/auth/logout",`{}`},
		{http.MethodGet,"/v1/devices",""},
		{http.MethodDelete,"/v1/devices/00000000-0000-4000-8000-000000000001",""},
		{http.MethodGet,"/v1/conversations",""},
		{http.MethodGet,"/v1/conversations/00000000-0000-4000-8000-000000000001/messages",""},
		{http.MethodPost,"/v1/conversations/00000000-0000-4000-8000-000000000001/messages",`{}`},
	}
	for _,tc:=range requests{
		rec:=httptest.NewRecorder()
		req:=httptest.NewRequest(tc.method,tc.path,strings.NewReader(tc.body))
		h.ServeHTTP(rec,req)
		if rec.Code!=http.StatusServiceUnavailable{t.Fatalf("%s %s status=%d",tc.method,tc.path,rec.Code)}
	}
}
