package migrate

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"io/fs"
	"path"
	"sort"
	"strconv"
	"strings"

	"github.com/jackc/pgx/v5"
	"github.com/yataypak/HayChat/server/migrations"
)

const advisoryLockKey int64 = 721934820146

// Up applies embedded migrations atomically and records their checksums.
// It deliberately runs as a separate deployment command, not during API startup.
func Up(ctx context.Context, databaseURL string) error {
	cfg, err := pgx.ParseConfig(strings.TrimSpace(databaseURL))
	if err != nil || strings.TrimSpace(databaseURL) == "" {
		return fmt.Errorf("invalid or missing DATABASE_URL")
	}
	// SQL migration files contain multiple statements. Simple protocol is used
	// only on this dedicated migration connection.
	cfg.DefaultQueryExecMode = pgx.QueryExecModeSimpleProtocol
	conn, err := pgx.ConnectConfig(ctx, cfg)
	if err != nil {
		return fmt.Errorf("connect to PostgreSQL: %w", err)
	}
	defer conn.Close(context.Background())

	tx, err := conn.Begin(ctx)
	if err != nil {
		return fmt.Errorf("begin migration transaction: %w", err)
	}
	defer func() { _ = tx.Rollback(context.Background()) }()

	if _, err = tx.Exec(ctx, "SELECT pg_advisory_xact_lock(721934820146)"); err != nil {
		return fmt.Errorf("acquire migration lock: %w", err)
	}
	if _, err = tx.Exec(ctx, `CREATE TABLE IF NOT EXISTS schema_migrations (
		version BIGINT PRIMARY KEY,
		name TEXT NOT NULL,
		checksum CHAR(64) NOT NULL,
		applied_at TIMESTAMPTZ NOT NULL DEFAULT now()
	)`); err != nil {
		return fmt.Errorf("create migration history: %w", err)
	}

	names, err := fs.Glob(migrations.Files, "*.up.sql")
	if err != nil {
		return fmt.Errorf("list embedded migrations: %w", err)
	}
	sort.Strings(names)
	for _, name := range names {
		version, err := migrationVersion(name)
		if err != nil {
			return err
		}
		sqlBytes, err := migrations.Files.ReadFile(name)
		if err != nil {
			return fmt.Errorf("read %s: %w", name, err)
		}
		sum := sha256.Sum256(sqlBytes)
		checksum := hex.EncodeToString(sum[:])

		var existingName, existingChecksum string
		err = tx.QueryRow(ctx, "SELECT name, checksum FROM schema_migrations WHERE version=$1", version).Scan(&existingName, &existingChecksum)
		if err == nil {
			if existingName != name || strings.TrimSpace(existingChecksum) != checksum {
				return fmt.Errorf("migration %d differs from the version already applied; add a new migration instead of editing history", version)
			}
			continue
		}
		if err != pgx.ErrNoRows {
			return fmt.Errorf("read migration history for %s: %w", name, err)
		}
		if _, err = tx.Exec(ctx, string(sqlBytes)); err != nil {
			return fmt.Errorf("apply %s: %w", name, err)
		}
		if _, err = tx.Exec(ctx, "INSERT INTO schema_migrations(version,name,checksum) VALUES($1,$2,$3)", version, name, checksum); err != nil {
			return fmt.Errorf("record %s: %w", name, err)
		}
	}
	if err := tx.Commit(ctx); err != nil {
		return fmt.Errorf("commit migrations: %w", err)
	}
	return nil
}

func migrationVersion(filename string) (int64, error) {
	base := path.Base(filename)
	prefix, ok := strings.CutSuffix(base, ".up.sql")
	if !ok {
		return 0, fmt.Errorf("invalid migration filename %q", filename)
	}
	parts := strings.SplitN(prefix, "_", 2)
	if len(parts) != 2 || parts[1] == "" {
		return 0, fmt.Errorf("migration filename must be NNN_name.up.sql: %q", filename)
	}
	version, err := strconv.ParseInt(parts[0], 10, 64)
	if err != nil || version < 1 {
		return 0, fmt.Errorf("invalid migration version in %q", filename)
	}
	return version, nil
}
