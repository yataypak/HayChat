-- A successful OTP exchange yields a short-lived, one-time grant. The raw
-- bearer token is returned once and only its SHA-256 hash is persisted.
CREATE TABLE phone_verification_grants (
    id UUID PRIMARY KEY,
    phone_e164 VARCHAR(16) NOT NULL,
    purpose VARCHAR(16) NOT NULL CHECK (purpose IN ('signup', 'login', 'change_phone')),
    token_hash BYTEA NOT NULL UNIQUE,
    expires_at TIMESTAMPTZ NOT NULL,
    consumed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
    CHECK (octet_length(token_hash) = 32),
    CHECK (expires_at > created_at)
);

CREATE INDEX phone_verification_grants_expiry_idx
    ON phone_verification_grants (expires_at)
    WHERE consumed_at IS NULL;
