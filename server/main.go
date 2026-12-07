package main

import (
	"context"
	"encoding/json"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/yataypak/HayChat/server/migrations"
)

type response struct {
	OK      bool   `json:"ok"`
	Service string `json:"service,omitempty"`
	Version string `json:"version,omitempty"`
	Error   string `json:"error,omitempty"`
}

type api struct {
	version  string
	db       *pgxpool.Pool
	tokenKey []byte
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
	mux.Handle("/v1/auth/me", method(http.MethodGet, func(w http.ResponseWriter, r *http.Request) {
		a.requireAuthentication(http.HandlerFunc(a.me)).ServeHTTP(w, r)
	}))
	mux.Handle("/v1/auth/sessions", method(http.MethodGet, func(w http.ResponseWriter, r *http.Request) {
		a.requireAuthentication(http.HandlerFunc(a.listSessions)).ServeHTTP(w, r)
	}))
	mux.Handle("/v1/auth/sessions/revoke", method(http.MethodPost, func(w http.ResponseWriter, r *http.Request) {
		a.requireAuthentication(http.HandlerFunc(a.revokeSessions)).ServeHTTP(w, r)
	}))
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

func main() {
	addr := strings.TrimSpace(os.Getenv("HAYCHAT_ADDR"))
	if addr == "" {
		addr = ":8080"
	}
	version := strings.TrimSpace(os.Getenv("HAYCHAT_VERSION"))
	if version == "" {
		version = "0.1.0-dev"
	}
	tokenKey := []byte(strings.TrimSpace(os.Getenv("HAYCHAT_ACCESS_TOKEN_KEY")))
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
		Addr: addr, Handler: api{version: version, db: db, tokenKey: tokenKey}.routes(),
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
