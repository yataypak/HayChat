-- Persistent, keyed metadata for login throttling. No phone numbers or IP
-- addresses are stored in this table.
CREATE TABLE auth_login_attempts (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    identifier_hash BYTEA NOT NULL CHECK (octet_length(identifier_hash)=32),
    ip_hash BYTEA NOT NULL CHECK (octet_length(ip_hash)=32),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX auth_login_identifier_recent_idx ON auth_login_attempts(identifier_hash,created_at DESC);
CREATE INDEX auth_login_ip_recent_idx ON auth_login_attempts(ip_hash,created_at DESC);
CREATE INDEX auth_login_created_at_idx ON auth_login_attempts(created_at DESC);
