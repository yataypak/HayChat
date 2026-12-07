package main

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"io"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	authservice "github.com/yataypak/HayChat/server/internal/auth"
	"github.com/yataypak/HayChat/server/migrations"
	"github.com/yataypak/HayChat/server/internal/sms"
	"github.com/yataypak/HayChat/server/internal/verification"
)

type response struct {
	OK      bool   `json:"ok"`
	Service string `json:"service,omitempty"`
	Version string `json:"version,omitempty"`
	Error   string `json:"error,omitempty"`
	VerificationToken string `json:"verification_token,omitempty"`
}

type api struct {
	version string
	db      *pgxpool.Pool
	verification *verification.Service
	auth *authservice.Service
}

func (a api) routes() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("/healthz", method(http.MethodGet, func(w http.ResponseWriter, _ *http.Request) {
		writeJSON(w, http.StatusOK, response{OK: true, Service: "haychat-api", Version: a.version})
	}))
	mux.HandleFunc("/readyz", method(http.MethodGet, func(w http.ResponseWriter, r *http.Request) {
		if a.db == nil {
			writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "database_not_configured"})
			return
		}
		ctx, cancel := context.WithTimeout(r.Context(), 1500*time.Millisecond)
		defer cancel()
		if err := a.db.Ping(ctx); err != nil {
			writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "database_unavailable"})
			return
		}
		var currentVersion int64
		if err := a.db.QueryRow(ctx, "SELECT COALESCE(MAX(version), 0) FROM schema_migrations").Scan(&currentVersion); err != nil || currentVersion != migrations.LatestVersion {
			writeJSON(w, http.StatusServiceUnavailable, response{OK: false, Error: "schema_not_current"})
			return
		}
		writeJSON(w, http.StatusOK, response{OK: true, Service: "haychat-api", Version: a.version})
	}))
	mux.HandleFunc("/v1/auth/register", method(http.MethodPost, a.register))
	mux.HandleFunc("/v1/auth/login", method(http.MethodPost, a.login))
	mux.HandleFunc("/v1/auth/refresh", method(http.MethodPost, a.refresh))
	mux.HandleFunc("/v1/auth/logout", method(http.MethodPost, a.logout))
	mux.HandleFunc("/v1/devices", method(http.MethodGet, a.requireAuth(a.listDevices)))
	mux.HandleFunc("/v1/devices/{deviceID}", method(http.MethodDelete, a.requireAuth(a.revokeDevice)))
	mux.HandleFunc("/v1/conversations", method(http.MethodGet, a.requireAuth(a.listConversations)))
	mux.HandleFunc("/v1/conversations/{conversationID}/messages", method(http.MethodGet, a.requireAuth(a.listConversationMessages)))
	mux.HandleFunc("/v1/conversations/{conversationID}/messages", method(http.MethodPost, a.requireAuth(a.sendEncryptedMessage)))
	mux.HandleFunc("/v1/auth/phone/request", method(http.MethodPost, a.requestPhoneCode))
	mux.HandleFunc("/v1/auth/phone/verify", method(http.MethodPost, a.verifyPhoneCode))
	mux.HandleFunc("/v1/meta", method(http.MethodGet, func(w http.ResponseWriter, _ *http.Request) {
		writeJSON(w, http.StatusOK, response{OK: true, Service: "haychat-api", Version: a.version})
	}))
	mux.HandleFunc("/", func(w http.ResponseWriter, _ *http.Request) {
		writeJSON(w, http.StatusNotFound, response{OK: false, Error: "not_found"})
	})
	return requestID(mux)
}

func method(want string, next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if r.Method != want {
			w.Header().Set("Allow", want)
			writeJSON(w, http.StatusMethodNotAllowed, response{OK: false, Error: "method_not_allowed"})
			return
		}
		next(w, r)
	}
}

func requestID(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		id := strings.TrimSpace(r.Header.Get("X-Request-ID"))
		if id == "" || len(id) > 128 {
			id = "hc-" + time.Now().UTC().Format("20060102T150405.000000000")
		}
		w.Header().Set("X-Request-ID", id)
		w.Header().Set("X-Content-Type-Options", "nosniff")
		w.Header().Set("Cache-Control", "no-store")
		next.ServeHTTP(w, r)
	})
}

func writeJSON(w http.ResponseWriter, status int, body response) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(body)
}

func openDatabase(ctx context.Context, databaseURL string) (*pgxpool.Pool, error) {
	if strings.TrimSpace(databaseURL) == "" {
		return nil, errors.New("DATABASE_URL is required")
	}
	cfg, err := pgxpool.ParseConfig(databaseURL)
	if err != nil {
		return nil, errors.New("invalid DATABASE_URL")
	}
	cfg.MaxConns = 20
	cfg.MinConns = 2
	cfg.MaxConnLifetime = time.Hour
	cfg.MaxConnIdleTime = 30 * time.Minute
	cfg.HealthCheckPeriod = time.Minute
	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		return nil, errors.New("could not configure database pool")
	}
	if err := pool.Ping(ctx); err != nil {
		pool.Close()
		return nil, errors.New("database connection check failed")
	}
	return pool, nil
}


type phoneRequest struct {
	Phone string `json:"phone"`
	Purpose string `json:"purpose"`
}
type phoneVerifyRequest struct {
	Phone string `json:"phone"`
	Purpose string `json:"purpose"`
	Code string `json:"code"`
}

func decodeRequest(w http.ResponseWriter, r *http.Request, dst any) bool {
	r.Body = http.MaxBytesReader(w, r.Body, 4096)
	dec := json.NewDecoder(r.Body)
	dec.DisallowUnknownFields()
	if err := dec.Decode(dst); err != nil { writeJSON(w, http.StatusBadRequest, response{OK:false, Error:"invalid_request"}); return false }
	if err := dec.Decode(&struct{}{}); err != io.EOF { writeJSON(w, http.StatusBadRequest, response{OK:false, Error:"invalid_request"}); return false }
	return true
}

func (a api) requestPhoneCode(w http.ResponseWriter, r *http.Request) {
	if a.verification == nil { writeJSON(w, http.StatusServiceUnavailable, response{OK:false, Error:"verification_unavailable"}); return }
	var req phoneRequest
	if !decodeRequest(w,r,&req) { return }
	if err := a.verification.Request(r.Context(), req.Phone, verification.RemoteIP(r.RemoteAddr), req.Purpose); err != nil {
		if errors.Is(err, verification.ErrRateLimited) { writeJSON(w,http.StatusTooManyRequests,response{OK:false,Error:"rate_limited"}); return }
		if errors.Is(err, verification.ErrInvalidPhone) || errors.Is(err, verification.ErrInvalidCode) || strings.Contains(err.Error(),"unsupported verification purpose") {
			writeJSON(w,http.StatusBadRequest,response{OK:false,Error:"invalid_request"}); return
		}
		log.Printf("phone verification request failed: %v", err)
		writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"verification_delivery_failed"})
		return
	}
	writeJSON(w,http.StatusAccepted,response{OK:true,Service:"haychat-api"})
}

func (a api) verifyPhoneCode(w http.ResponseWriter, r *http.Request) {
	if a.verification == nil { writeJSON(w, http.StatusServiceUnavailable, response{OK:false, Error:"verification_unavailable"}); return }
	var req phoneVerifyRequest
	if !decodeRequest(w,r,&req) { return }
	token, err := a.verification.Verify(r.Context(),req.Phone,req.Purpose,req.Code)
	if err != nil {
		if errors.Is(err,verification.ErrInvalidCode) { writeJSON(w,http.StatusBadRequest,response{OK:false,Error:"invalid_or_expired_code"}); return }
		log.Printf("phone verification failed: %v",err)
		writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"verification_failed"})
		return
	}
	writeJSON(w,http.StatusOK,response{OK:true,Service:"haychat-api",VerificationToken:token})
}

func verificationFromEnvironment(db *pgxpool.Pool) *verification.Service {
	if db == nil { return nil }
	encoded := strings.TrimSpace(os.Getenv("HAYCHAT_OTP_HMAC_SECRET"))
	secret, err := base64.StdEncoding.DecodeString(encoded)
	if err != nil || len(secret) < 32 {
		log.Print("phone verification disabled: HAYCHAT_OTP_HMAC_SECRET must be base64-encoded 32+ random bytes")
		return nil
	}
	sender := sms.Twilio{
		AccountSID: os.Getenv("TWILIO_ACCOUNT_SID"),
		AuthToken: os.Getenv("TWILIO_AUTH_TOKEN"),
		From: os.Getenv("TWILIO_FROM_NUMBER"),
	}
	service, err := verification.New(db,secret,sender)
	if err != nil { log.Printf("phone verification disabled: %v",err); return nil }
	if strings.TrimSpace(sender.AccountSID)=="" || strings.TrimSpace(sender.AuthToken)=="" || strings.TrimSpace(sender.From)=="" {
		log.Print("phone verification disabled: configure TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN and TWILIO_FROM_NUMBER")
		return nil
	}
	return service
}


type registerRequest struct {
	Phone string `json:"phone"`
	Email string `json:"email"`
	Username string `json:"username"`
	DisplayName string `json:"display_name"`
	Password string `json:"password"`
	VerificationToken string `json:"verification_token"`
	DeviceName string `json:"device_name"`
	Platform string `json:"platform"`
}
type loginRequest struct {
	Identifier string `json:"identifier"`
	Phone string `json:"phone"`
	Password string `json:"password"`
	DeviceName string `json:"device_name"`
	Platform string `json:"platform"`
}
type refreshRequest struct { RefreshToken string `json:"refresh_token"` }

func writeSession(w http.ResponseWriter, status int, session authservice.Session) {
	w.Header().Set("Content-Type","application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(session)
}

func (a api) register(w http.ResponseWriter,r *http.Request) {
	if a.auth==nil { writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"auth_unavailable"});return }
	var req registerRequest
	if !decodeRequest(w,r,&req){return}
	session,err:=a.auth.Register(r.Context(),authservice.RegisterInput{Phone:req.Phone,Email:req.Email,Username:req.Username,DisplayName:req.DisplayName,Password:req.Password,VerificationToken:req.VerificationToken,DeviceName:req.DeviceName,Platform:req.Platform})
	if err!=nil {
		switch {
		case errors.Is(err,authservice.ErrInvalidRequest),errors.Is(err,authservice.ErrWeakPassword),errors.Is(err,authservice.ErrInvalidCredentials):
			writeJSON(w,http.StatusBadRequest,response{OK:false,Error:"invalid_registration"});return
		case errors.Is(err,authservice.ErrAccountExists):
			writeJSON(w,http.StatusConflict,response{OK:false,Error:"account_already_exists"});return
		default:
			log.Printf("account registration failed: %v",err)
			writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"registration_unavailable"});return
		}
	}
	writeSession(w,http.StatusCreated,session)
}

func (a api) login(w http.ResponseWriter,r *http.Request) {
	if a.auth==nil { writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"auth_unavailable"});return }
	var req loginRequest
	if !decodeRequest(w,r,&req){return}
	session,err:=a.auth.Login(r.Context(),authservice.LoginInput{Identifier:req.Identifier,Phone:req.Phone,Password:req.Password,DeviceName:req.DeviceName,Platform:req.Platform}, verification.RemoteIP(r.RemoteAddr))
	if err!=nil {
		if errors.Is(err,authservice.ErrInvalidCredentials){writeJSON(w,http.StatusUnauthorized,response{OK:false,Error:"invalid_credentials"});return}
		if errors.Is(err,authservice.ErrRateLimited){writeJSON(w,http.StatusTooManyRequests,response{OK:false,Error:"rate_limited"});return}
		if errors.Is(err,authservice.ErrDeviceLimit){writeJSON(w,http.StatusConflict,response{OK:false,Error:"device_limit_reached"});return}
		log.Printf("account login failed: %v",err)
		writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"login_unavailable"});return
	}
	writeSession(w,http.StatusOK,session)
}

func (a api) refresh(w http.ResponseWriter,r *http.Request) {
	if a.auth==nil { writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"auth_unavailable"});return }
	var req refreshRequest
	if !decodeRequest(w,r,&req){return}
	session,err:=a.auth.Refresh(r.Context(),req.RefreshToken)
	if err!=nil {
		if errors.Is(err,authservice.ErrInvalidCredentials){writeJSON(w,http.StatusUnauthorized,response{OK:false,Error:"invalid_refresh_token"});return}
		log.Printf("session refresh failed: %v",err)
		writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"refresh_unavailable"});return
	}
	writeSession(w,http.StatusOK,session)
}

func (a api) logout(w http.ResponseWriter,r *http.Request) {
	if a.auth==nil { writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"auth_unavailable"});return }
	var req refreshRequest
	if !decodeRequest(w,r,&req){return}
	if err:=a.auth.Logout(r.Context(),req.RefreshToken);err!=nil {
		log.Printf("session logout failed: %v",err)
		writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"logout_unavailable"});return
	}
	writeJSON(w,http.StatusOK,response{OK:true})
}


func (a api) requireAuth(next func(http.ResponseWriter,*http.Request,authservice.Claims)) http.HandlerFunc {
	return func(w http.ResponseWriter,r *http.Request){
		if a.auth==nil{writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"auth_unavailable"});return}
		parts:=strings.Fields(r.Header.Get("Authorization"))
		if len(parts)!=2||!strings.EqualFold(parts[0],"Bearer"){writeJSON(w,http.StatusUnauthorized,response{OK:false,Error:"unauthorized"});return}
		claims,err:=a.auth.Authenticate(r.Context(),parts[1])
		if err!=nil{writeJSON(w,http.StatusUnauthorized,response{OK:false,Error:"unauthorized"});return}
		next(w,r,claims)
	}
}

func (a api) listDevices(w http.ResponseWriter,r *http.Request,claims authservice.Claims){
	devices,err:=a.auth.ListDevices(r.Context(),claims.Subject)
	if err!=nil{writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"devices_unavailable"});return}
	w.Header().Set("Content-Type","application/json; charset=utf-8")
	_ = json.NewEncoder(w).Encode(devices)
}

func (a api) revokeDevice(w http.ResponseWriter,r *http.Request,claims authservice.Claims){
	deviceID:=r.PathValue("deviceID")
	if err:=a.auth.RevokeDevice(r.Context(),claims.Subject,deviceID);err!=nil{
		if errors.Is(err,authservice.ErrInvalidRequest){writeJSON(w,http.StatusNotFound,response{OK:false,Error:"device_not_found"});return}
		writeJSON(w,http.StatusServiceUnavailable,response{OK:false,Error:"device_revoke_unavailable"});return
	}
	writeJSON(w,http.StatusOK,response{OK:true})
}

func authFromEnvironment(db *pgxpool.Pool) *authservice.Service {
	if db==nil{return nil}
	encoded:=strings.TrimSpace(os.Getenv("HAYCHAT_ACCESS_TOKEN_SECRET"))
	secret,err:=base64.StdEncoding.DecodeString(encoded)
	if err!=nil||len(secret)<32 {
		log.Print("authentication disabled: HAYCHAT_ACCESS_TOKEN_SECRET must be base64-encoded 32+ random bytes")
		return nil
	}
	service,err:=authservice.New(db,secret)
	if err!=nil{log.Printf("authentication disabled: %v",err);return nil}
	return service
}

func main() {
	addr := strings.TrimSpace(os.Getenv("HAYCHAT_ADDR"))
	if addr == "" {
		addr = ":8080"
	}
	version := strings.TrimSpace(os.Getenv("HAYCHAT_VERSION"))
	if version == "" {
		version = "0.1.0-dev"
	}
	var db *pgxpool.Pool
	if databaseURL := strings.TrimSpace(os.Getenv("DATABASE_URL")); databaseURL != "" {
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		pool, err := openDatabase(ctx, databaseURL)
		cancel()
		if err != nil {
			log.Fatalf("database startup: %v", err)
		}
		db = pool
		defer db.Close()
	}
	server := &http.Server{
		Addr: addr, Handler: api{version: version, db: db, verification: verificationFromEnvironment(db), auth: authFromEnvironment(db)}.routes(),
		ReadHeaderTimeout: 5 * time.Second, ReadTimeout: 10 * time.Second,
		WriteTimeout: 15 * time.Second, IdleTimeout: 60 * time.Second,
	}
	stopped := make(chan os.Signal, 1)
	signal.Notify(stopped, syscall.SIGINT, syscall.SIGTERM)
	go func() {
		<-stopped
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		if err := server.Shutdown(ctx); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Printf("graceful shutdown: %v", err)
		}
	}()
	log.Printf("HayChat API listening on %s", addr)
	if err := server.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		log.Fatal(err)
	}
}
