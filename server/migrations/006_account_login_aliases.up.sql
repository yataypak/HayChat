-- Optional account login aliases. Existing phone-only accounts remain valid.
ALTER TABLE accounts
    ADD COLUMN email VARCHAR(254),
    ADD COLUMN username VARCHAR(32);

ALTER TABLE accounts
    ADD CONSTRAINT accounts_email_format_check
        CHECK (email IS NULL OR (length(email) BETWEEN 3 AND 254 AND email = lower(btrim(email)))),
    ADD CONSTRAINT accounts_username_format_check
        CHECK (username IS NULL OR username ~ '^[a-z0-9_]{3,32}$');

CREATE UNIQUE INDEX accounts_email_lower_unique_idx
    ON accounts (lower(email)) WHERE email IS NOT NULL;
CREATE UNIQUE INDEX accounts_username_lower_unique_idx
    ON accounts (lower(username)) WHERE username IS NOT NULL;
