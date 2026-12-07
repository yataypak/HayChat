-- Username-first accounts: phone numbers remain optional and are never required
-- for registration or login. Existing phone-based accounts receive stable
-- generated usernames so this migration is safe for populated installations.
ALTER TABLE accounts ADD COLUMN username VARCHAR(32);

UPDATE accounts
SET username = 'user_' || replace(id::text, '-', '')
WHERE username IS NULL;

ALTER TABLE accounts ALTER COLUMN username SET NOT NULL;
ALTER TABLE accounts ALTER COLUMN phone_e164 DROP NOT NULL;

ALTER TABLE accounts
    ADD CONSTRAINT accounts_username_format_check
    CHECK (username ~ '^[a-z0-9_]{3,32}$');

CREATE UNIQUE INDEX accounts_username_lower_unique_idx
    ON accounts (lower(username));

ALTER TABLE accounts
    ADD CONSTRAINT accounts_phone_e164_check
    CHECK (phone_e164 IS NULL OR phone_e164 ~ '^\+[1-9][0-9]{7,14}$');
