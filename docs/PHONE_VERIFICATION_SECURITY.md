# HayChat phone verification security

The backend now exposes signup OTP request and verification endpoints, persists only keyed code digests, and can deliver messages through Twilio. A successful check returns a one-time, ten-minute verification grant; it is not an authenticated session.

## Required integration contract

- Generate a six-digit code with a cryptographically secure random source. Preserve leading zeroes.
- Configure a dedicated random secret of at least 32 bytes (for example, 32 random bytes encoded as base64 in the deployment secret manager). Never reuse the JWT signing key.
- Store only the HMAC-SHA256 digest returned by `internal/otp.Digest`; never store or log the plaintext code.
- Bind every digest to the normalized E.164 phone number and purpose (`signup`, `login`, or `change_phone`).
- Send the code through a configured SMS provider. Provider credentials belong in secret storage, never source control.
- Use a five-minute challenge expiry, cap attempts at five, and enforce per-phone (3/15 minutes), per-IP (10/hour), and global (1000/minute) send limits.
- Verification must lock the challenge row (or use an equivalent atomic conditional update), check expiry and attempt count, increment failed attempts, and consume a successful challenge exactly once in the same transaction.
- Do not reveal whether a phone number is registered. Use generic responses and avoid account enumeration.
- Hash request IP metadata with a separate domain in the HMAC helper; do not persist raw IP addresses in challenge records.
- Only issue an authenticated session after a successful, purpose-correct challenge and account policy checks.

## Configuration

Set `HAYCHAT_OTP_HMAC_SECRET` to base64-encoded output of a cryptographically random 32-byte secret. Configure `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, and `TWILIO_FROM_NUMBER` in the deployment secret manager. Never commit these values. In Docker Compose, the verification endpoints remain disabled until all values and the database are configured.

## Important limitation

Registration now consumes the one-time grant in the same PostgreSQL transaction as account, device, and refresh-session creation. Access/refresh token handling is available, but trusted-proxy IP handling, provider account controls, operational monitoring, and production security review remain necessary. Login throttling and device revocation endpoints are implemented in the auth foundation. Configure `HAYCHAT_ACCESS_TOKEN_SECRET` as a separate base64-encoded 32+ byte random secret; never reuse the OTP HMAC secret.
