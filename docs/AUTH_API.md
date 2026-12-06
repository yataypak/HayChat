# HayChat authentication API

All endpoints use HTTPS in deployed environments. JSON request bodies are limited to 4 KiB. Responses include `Cache-Control: no-store`. Never log verification codes, verification grants, passwords, access tokens, or refresh tokens.

## Required server configuration

- `DATABASE_URL`: PostgreSQL connection string.
- `HAYCHAT_OTP_HMAC_SECRET`: base64-encoded cryptographically random secret of at least 32 bytes.
- `HAYCHAT_ACCESS_TOKEN_SECRET`: a separate base64-encoded random secret of at least 32 bytes.
- `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_FROM_NUMBER`: Twilio sender configuration.

Generate independent secrets with `openssl rand -base64 32`. Keep all credentials in a deployment secret manager. Phone verification and authentication endpoints stay disabled unless the database and required secrets/provider settings are available.

## Signup flow

1. Request a code:

```http
POST /v1/auth/phone/request
Content-Type: application/json

{"phone":"+905551112233","purpose":"signup"}
```

A successful request returns HTTP 202. Codes expire after five minutes. Limits are three sends per phone per 15 minutes, ten per peer IP per hour, and 1000 total per minute. A new request invalidates the previous active code for that phone.

2. Verify the code:

```http
POST /v1/auth/phone/verify
Content-Type: application/json

{"phone":"+905551112233","purpose":"signup","code":"123456"}
```

A successful verification returns a one-time `verification_token`, valid for ten minutes. The server stores only its SHA-256 hash. Treat the token as a bearer credential.

3. Register:

```http
POST /v1/auth/register
Content-Type: application/json

{
  "phone":"+905551112233",
  "email":"user@example.com",
  "username":"haychat_user",
  "display_name":"Example User",
  "password":"use-a-long-unique-password",
  "verification_token":"<one-time-token>",
  "device_name":"Android phone",
  "platform":"android"
}
```

Registration consumes the grant in the same transaction as account, device, and refresh-session creation. Passwords are hashed with Argon2id (64 MiB, 3 iterations, 2 lanes). The password policy is 12–128 bytes.

## Login and session lifecycle

- `POST /v1/auth/login`: `identifier`, `password`, `device_name`, and `platform`. The identifier may be an E.164 phone number, an email address, or a username. For backwards compatibility, `phone` is accepted when `identifier` is omitted. Email and username are normalized to lowercase.
- `POST /v1/auth/refresh`: `refresh_token`. The refresh token rotates on success; discard the old token immediately.
- `POST /v1/auth/logout`: `refresh_token`. Revokes the associated session.
- `GET /v1/devices`: requires `Authorization: Bearer <access_token>`.
- `DELETE /v1/devices/{deviceID}`: requires the same bearer access token and revokes that device and all its refresh sessions.

Access tokens are HS256 JWTs valid for 15 minutes and are bound to a database session. Every authenticated device request checks that the account, device, and session remain active. Refresh tokens are random opaque values valid for 30 days, stored only as SHA-256 hashes, and rotated transactionally. Login is limited to five attempts per keyed identifier hash and 30 per keyed peer-IP hash per 15 minutes. A maximum of ten active devices is allowed per account.

Email and username are optional aliases attached to the same phone-verified account. The current signup flow still requires a verified phone number; email-based signup, email ownership verification, password reset, and account recovery are not yet implemented. Do not mark an email address as verified based solely on registration input.\n\n## Current boundaries

This API foundation does not yet implement WebSocket authentication/message delivery, end-to-end encryption, push notifications, account recovery, or trusted-proxy IP parsing. Use a trusted TLS reverse proxy, configure provider-level SMS protections, and complete a security review before production use.
