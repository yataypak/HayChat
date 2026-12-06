# HayChat phone verification security

This stage adds reusable OTP cryptographic primitives only. It does not expose public endpoints, deliver SMS, or authenticate accounts.

## Required integration contract

- Generate a six-digit code with a cryptographically secure random source. Preserve leading zeroes.
- Configure a dedicated random secret of at least 32 bytes (for example, 32 random bytes encoded as base64 in the deployment secret manager). Never reuse the JWT signing key.
- Store only the HMAC-SHA256 digest returned by `internal/otp.Digest`; never store or log the plaintext code.
- Bind every digest to the normalized E.164 phone number and purpose (`signup`, `login`, or `change_phone`).
- Send the code through a configured SMS provider. Provider credentials belong in secret storage, never source control.
- Use a short expiry (typically five minutes), cap attempts at five, and enforce per-phone, per-IP, and global send limits.
- Verification must lock the challenge row (or use an equivalent atomic conditional update), check expiry and attempt count, increment failed attempts, and consume a successful challenge exactly once in the same transaction.
- Do not reveal whether a phone number is registered. Use generic responses and avoid account enumeration.
- Hash request IP metadata with a separate domain in the HMAC helper; do not persist raw IP addresses in challenge records.
- Only issue an authenticated session after a successful, purpose-correct challenge and account policy checks.

## Important limitation

The helpers in this package do not provide rate limiting, database transactionality, SMS delivery, account registration, or session issuance. Those must be implemented together in the HTTP/service layer before the feature is exposed to users. Have the final flow reviewed and tested before production use.
