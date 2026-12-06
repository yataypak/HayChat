-- Indexes for rate-limit counters and recent challenge scans.
CREATE INDEX phone_verification_ip_recent_idx
    ON phone_verification_challenges (request_ip_hash, created_at DESC)
    WHERE request_ip_hash IS NOT NULL;

CREATE INDEX phone_verification_created_at_idx
    ON phone_verification_challenges (created_at DESC);
