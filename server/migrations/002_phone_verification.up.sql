-- Phone verification challenges. OTPs are stored only as keyed digests, never plaintext.
CREATE TABLE phone_verification_challenges (
    id UUID PRIMARY KEY,
    phone_e164 VARCHAR(16) NOT NULL,
    purpose VARCHAR(16) NOT NULL
        CHECK (purpose IN ('signup', 'login', 'change_phone')),
    code_digest BYTEA NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL,
    consumed_at TIMESTAMPTZ,
    attempt_count SMALLINT NOT NULL DEFAULT 0
        CHECK (attempt_count BETWEEN 0 AND 5),
    request_ip_hash BYTEA,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
    CHECK (octet_length(code_digest) = 32),
    CHECK (request_ip_hash IS NULL OR octet_length(request_ip_hash) = 32),
    CHECK (expires_at > created_at)
);

CREATE INDEX phone_verification_phone_recent_idx
    ON phone_verification_challenges (phone_e164, purpose, created_at DESC);

CREATE INDEX phone_verification_expiry_idx
    ON phone_verification_challenges (expires_at)
    WHERE consumed_at IS NULL;
