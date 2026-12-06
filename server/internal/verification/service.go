// Package verification coordinates OTP persistence, delivery, throttling and
// one-time verification grants.
package verification

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"errors"
	"fmt"
	"net"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/yataypak/HayChat/server/internal/otp"
	"github.com/yataypak/HayChat/server/internal/sms"
)

var (
	ErrRateLimited = errors.New("verification request rate limited")
	ErrInvalidPhone = otp.ErrInvalidPhone
	ErrInvalidCode = errors.New("verification code is invalid or expired")
	ErrUnavailable = errors.New("phone verification is unavailable")
)

const (
	challengeLifetime = 5 * time.Minute
	grantLifetime = 10 * time.Minute
	maxPhoneRequests = 3
	maxIPRequests = 10
	maxAttempts = 5
)

type Service struct {
	db *pgxpool.Pool
	secret []byte
	sender sms.Provider
	now func() time.Time
}

func New(db *pgxpool.Pool, secret []byte, sender sms.Provider) (*Service, error) {
	if db == nil || len(secret) < 32 || sender == nil { return nil, ErrUnavailable }
	return &Service{db:db, secret:append([]byte(nil), secret...), sender:sender, now:time.Now}, nil
}

func (s *Service) Request(ctx context.Context, phone, remoteIP, purpose string) error {
	phone = strings.TrimSpace(phone)
	if purpose != "signup" { return errors.New("unsupported verification purpose") }
	code, err := otp.Generate()
	if err != nil { return errors.New("could not generate verification code") }
	digest, err := otp.Digest(s.secret, phone, purpose, code)
	if err != nil { return err }
	ipHash, err := otp.HashRequestIP(s.secret, remoteIP)
	if err != nil { return err }
	id, err := newUUID()
	if err != nil { return errors.New("could not create verification challenge") }
	now := s.now().UTC()

	tx, err := s.db.BeginTx(ctx, pgx.TxOptions{})
	if err != nil { return errors.New("could not start verification request") }
	defer func(){ _ = tx.Rollback(context.Background()) }()
	// Serialize requests by phone so simultaneous requests cannot bypass the
	// per-phone counter. IP limits are checked in the same transaction.
	if _, err = tx.Exec(ctx, "SELECT pg_advisory_xact_lock(hashtextextended($1, 0))", "otp-phone:"+phone); err != nil {
		return errors.New("could not reserve verification request")
	}
	var phoneCount, ipCount int
	if err = tx.QueryRow(ctx, "SELECT count(*) FROM phone_verification_challenges WHERE phone_e164=$1 AND created_at > $2", phone, now.Add(-15*time.Minute)).Scan(&phoneCount); err != nil {
		return errors.New("could not check verification limits")
	}
	if err = tx.QueryRow(ctx, "SELECT count(*) FROM phone_verification_challenges WHERE request_ip_hash=$1 AND created_at > $2", ipHash, now.Add(-time.Hour)).Scan(&ipCount); err != nil {
		return errors.New("could not check verification limits")
	}
	if phoneCount >= maxPhoneRequests || ipCount >= maxIPRequests { return ErrRateLimited }
	_, err = tx.Exec(ctx, `INSERT INTO phone_verification_challenges
		(id, phone_e164, purpose, code_digest, expires_at, request_ip_hash)
		VALUES ($1,$2,$3,$4,$5,$6)`, id, phone, purpose, digest, now.Add(challengeLifetime), ipHash)
	if err != nil { return errors.New("could not store verification challenge") }
	if err = tx.Commit(ctx); err != nil { return errors.New("could not save verification challenge") }

	sendCtx, cancel := context.WithTimeout(ctx, 9*time.Second)
	defer cancel()
	if err = s.sender.SendVerification(sendCtx, phone, code); err != nil {
		_, _ = s.db.Exec(context.Background(), "UPDATE phone_verification_challenges SET consumed_at=now() WHERE id=$1 AND consumed_at IS NULL", id)
		return errors.New("SMS delivery failed; request a new code")
	}
	return nil
}

// Verify consumes the latest eligible challenge and returns a short-lived
// bearer grant. Only the grant hash is stored; the grant can be consumed once
// by a later account-registration/login operation.
func (s *Service) Verify(ctx context.Context, phone, purpose, code string) (string, error) {
	phone = strings.TrimSpace(phone)
	if purpose != "signup" { return "", ErrInvalidCode }
	tx, err := s.db.BeginTx(ctx, pgx.TxOptions{})
	if err != nil { return "", errors.New("could not verify code") }
	defer func(){ _ = tx.Rollback(context.Background()) }()
	var id string
	var expected []byte
	var expires time.Time
	var attempts int
	err = tx.QueryRow(ctx, `SELECT id::text, code_digest, expires_at, attempt_count
		FROM phone_verification_challenges
		WHERE phone_e164=$1 AND purpose=$2 AND consumed_at IS NULL
		ORDER BY created_at DESC LIMIT 1 FOR UPDATE`, phone, purpose).Scan(&id, &expected, &expires, &attempts)
	if errors.Is(err, pgx.ErrNoRows) { return "", ErrInvalidCode }
	if err != nil { return "", errors.New("could not read verification challenge") }
	now := s.now().UTC()
	if attempts >= maxAttempts || !now.Before(expires) {
		if _, err = tx.Exec(ctx, "UPDATE phone_verification_challenges SET consumed_at=$2 WHERE id=$1", id, now); err != nil { return "", errors.New("could not expire verification challenge") }
		if err = tx.Commit(ctx); err != nil { return "", errors.New("could not expire verification challenge") }
		return "", ErrInvalidCode
	}
	valid, digestErr := otp.Verify(s.secret, phone, purpose, code, expected, expires, now)
	if digestErr != nil { return "", ErrInvalidCode }
	if !valid {
		if _, err = tx.Exec(ctx, `UPDATE phone_verification_challenges
			SET attempt_count=attempt_count+1,
			    consumed_at=CASE WHEN attempt_count+1 >= $2 THEN $3 ELSE consumed_at END
			WHERE id=$1`, id, maxAttempts, now); err != nil { return "", errors.New("could not record verification attempt") }
		if err = tx.Commit(ctx); err != nil { return "", errors.New("could not record verification attempt") }
		return "", ErrInvalidCode
	}
	if _, err = tx.Exec(ctx, "UPDATE phone_verification_challenges SET consumed_at=$2 WHERE id=$1", id, now); err != nil {
		return "", errors.New("could not consume verification challenge")
	}
	raw := make([]byte, 32)
	if _, err = rand.Read(raw); err != nil { return "", errors.New("could not issue verification grant") }
	grant := base64.RawURLEncoding.EncodeToString(raw)
	hash := sha256.Sum256([]byte(grant))
	grantID, err := newUUID()
	if err != nil { return "", errors.New("could not issue verification grant") }
	_, err = tx.Exec(ctx, `INSERT INTO phone_verification_grants
		(id, phone_e164, purpose, token_hash, expires_at)
		VALUES ($1,$2,$3,$4,$5)`, grantID, phone, purpose, hash[:], now.Add(grantLifetime))
	if err != nil { return "", errors.New("could not save verification grant") }
	if err = tx.Commit(ctx); err != nil { return "", errors.New("could not complete verification") }
	return grant, nil
}

// ConsumeGrant atomically validates and consumes a grant. It is intended to
// be called inside the same transaction as the account or session operation;
// callers should use ConsumeGrantTx for that purpose.
func ConsumeGrantTx(ctx context.Context, tx pgx.Tx, phone, purpose, grant string, now time.Time) error {
	if len(grant) < 40 || len(grant) > 64 { return ErrInvalidCode }
	hash := sha256.Sum256([]byte(grant))
	tag, err := tx.Exec(ctx, `UPDATE phone_verification_grants
		SET consumed_at=$4
		WHERE phone_e164=$1 AND purpose=$2 AND token_hash=$3
		  AND consumed_at IS NULL AND expires_at > $4`, phone, purpose, hash[:], now.UTC())
	if err != nil { return errors.New("could not validate verification grant") }
	if tag.RowsAffected() != 1 { return ErrInvalidCode }
	return nil
}

func newUUID() (string, error) {
	var b [16]byte
	if _, err := rand.Read(b[:]); err != nil { return "", err }
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	h := hex.EncodeToString(b[:])
	return fmt.Sprintf("%s-%s-%s-%s-%s", h[:8], h[8:12], h[12:16], h[16:20], h[20:]), nil
}

// RemoteIP returns the socket peer only. Forwarded headers must be handled by
// a separately configured trusted-proxy layer, never trusted by default.
func RemoteIP(remoteAddr string) string {
	host, _, err := net.SplitHostPort(remoteAddr)
	if err == nil { return host }
	return strings.TrimSpace(remoteAddr)
}
