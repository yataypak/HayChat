package migrations

import "embed"

// Files contains the versioned, forward-only SQL migrations.
//
//go:embed *.up.sql
var Files embed.FS

const LatestVersion int64 = 3
