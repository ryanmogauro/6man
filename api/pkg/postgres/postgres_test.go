package postgres

import (
	"os"
	"testing"
	"time"
)

func TestDefaultConfig(t *testing.T) {
	cfg := DefaultConfig("postgresql://user:pw@host:6543/db")

	if cfg.ConnString == "" {
		t.Error("ConnString not carried through")
	}
	// Guards the unit: a bare 5*60 would be 300ns.
	if cfg.ConnMaxLifetime != 5*time.Minute {
		t.Errorf("ConnMaxLifetime = %v, want 5m", cfg.ConnMaxLifetime)
	}
	if cfg.ConnMaxLifetime < time.Second {
		t.Errorf("ConnMaxLifetime %v is sub-second; likely a missing time unit", cfg.ConnMaxLifetime)
	}
	if cfg.MaxIdleConns > cfg.MaxOpenConns {
		t.Errorf("MaxIdleConns %d exceeds MaxOpenConns %d", cfg.MaxIdleConns, cfg.MaxOpenConns)
	}
	if cfg.MaxOpenConns <= 0 {
		t.Errorf("MaxOpenConns = %d, want positive", cfg.MaxOpenConns)
	}
}

func TestFromEnv(t *testing.T) {
	t.Run("missing variable is an error", func(t *testing.T) {
		t.Setenv("SUPABASE_STRING", "")
		if _, err := FromEnv(); err == nil {
			t.Error("expected an error when SUPABASE_STRING is unset")
		}
	})

	t.Run("reads the variable", func(t *testing.T) {
		t.Setenv("SUPABASE_STRING", "postgresql://user:pw@host:6543/db")
		cfg, err := FromEnv()
		if err != nil {
			t.Fatalf("FromEnv: %v", err)
		}
		if cfg.ConnString != "postgresql://user:pw@host:6543/db" {
			t.Errorf("ConnString = %q", cfg.ConnString)
		}
	})
}

func TestOpen_RequiresConnString(t *testing.T) {
	if _, err := Open(Config{}); err == nil {
		t.Error("expected an error for an empty ConnString")
	}
}

func TestOpen_RejectsMalformedConnString(t *testing.T) {
	_, err := Open(Config{ConnString: "://not a dsn", MaxOpenConns: 1})
	if err == nil {
		t.Error("expected a parse error for a malformed connection string")
	}
}

// The pooler on port 6543 is transaction-mode; the driver must be configured
// for it. This asserts the documented default rather than reaching into pgx.
func TestOpen_LiveConnectionUsesSimpleProtocol(t *testing.T) {
	if os.Getenv("SUPABASE_STRING") == "" {
		t.Skip("SUPABASE_STRING not set")
	}
	cfg, err := FromEnv()
	if err != nil {
		t.Fatalf("FromEnv: %v", err)
	}
	db, err := Open(cfg)
	if err != nil {
		t.Fatalf("Open: %v", err)
	}
	defer db.Close()

	// Two different parameter counts back to back on the same pool; under the
	// extended protocol through a transaction pooler this is where the unnamed
	// prepared statement collides.
	var one, two int
	if err := db.QueryRow(`SELECT $1::int`, 1).Scan(&one); err != nil {
		t.Fatalf("single-parameter query: %v", err)
	}
	if err := db.QueryRow(`SELECT $1::int + $2::int`, 1, 1).Scan(&two); err != nil {
		t.Fatalf("two-parameter query: %v", err)
	}
	if one != 1 || two != 2 {
		t.Errorf("unexpected results: %d, %d", one, two)
	}
}
