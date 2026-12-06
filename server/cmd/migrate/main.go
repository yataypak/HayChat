package main

import (
	"context"
	"log"
	"os"
	"strings"
	"time"

	"github.com/yataypak/HayChat/server/internal/migrate"
)

func main() {
	databaseURL := strings.TrimSpace(os.Getenv("DATABASE_URL"))
	if databaseURL == "" {
		log.Fatal("DATABASE_URL is required")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Minute)
	defer cancel()
	if err := migrate.Up(ctx, databaseURL); err != nil {
		log.Fatal(err)
	}
	log.Print("HayChat database migrations are up to date")
}
