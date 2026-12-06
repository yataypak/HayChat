package migrate

import "testing"

func TestMigrationVersion(t *testing.T) {
	tests := []struct {
		name string
		want int64
		ok bool
	}{
		{"001_initial_schema.up.sql", 1, true},
		{"012_add_device_keys.up.sql", 12, true},
		{"0_invalid.up.sql", 0, false},
		{"no_version.up.sql", 0, false},
		{"001.up.sql", 0, false},
		{"001_bad.sql", 0, false},
	}
	for _, tt := range tests {
		got, err := migrationVersion(tt.name)
		if (err == nil) != tt.ok {
			t.Errorf("%s: err=%v, want ok=%v", tt.name, err, tt.ok)
		}
		if err == nil && got != tt.want {
			t.Errorf("%s: got %d, want %d", tt.name, got, tt.want)
		}
	}
}
