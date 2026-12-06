DROP INDEX IF EXISTS accounts_username_lower_unique_idx;
DROP INDEX IF EXISTS accounts_email_lower_unique_idx;
ALTER TABLE accounts
    DROP CONSTRAINT IF EXISTS accounts_username_format_check,
    DROP CONSTRAINT IF EXISTS accounts_email_format_check,
    DROP COLUMN IF EXISTS username,
    DROP COLUMN IF EXISTS email;
