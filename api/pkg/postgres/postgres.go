// Package postgres builds the application's Postgres connection pool.
package postgres

import (
	"database/sql"
	"fmt"
	"os"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/stdlib"
)

// Config tunes the connection pool. The zero value is not useful; use
// DefaultConfig and adjust from there.
type Config struct {
	// ConnString is a Postgres URL. Required.
	ConnString string

	MaxOpenConns    int
	MaxIdleConns    int
	ConnMaxLifetime time.Duration
	ConnMaxIdleTime time.Duration
}

// DefaultConfig returns pool settings suitable for serving HTTP traffic through
// a connection pooler.
func DefaultConfig(connString string) Config {
	return Config{
		ConnString:      connString,
		MaxOpenConns:    25,
		MaxIdleConns:    5,
		ConnMaxLifetime: 5 * time.Minute,
		ConnMaxIdleTime: 1 * time.Minute,
	}
}

// FromEnv reads SUPABASE_STRING and returns the default configuration for it.
func FromEnv() (Config, error) {
	connString := os.Getenv("SUPABASE_STRING")
	if connString == "" {
		return Config{}, fmt.Errorf("SUPABASE_STRING is not set")
	}
	return DefaultConfig(connString), nil
}

// Open returns a connection pool configured for a transaction-mode pooler
// (Supabase's port 6543, pgbouncer).
//
// The driver runs in simple-protocol mode deliberately. Under transaction
// pooling a client's statements are not pinned to one server connection, so the
// extended protocol's Parse/Bind pair can straddle two connections: a query
// binding N arguments then meets a prepared statement left behind by a query
// taking M, and Postgres rejects it with
//
//	bind message supplies N parameters, but prepared statement "" requires M
//
// Simple protocol sends each statement whole, so nothing is left behind to
// collide with. pgx still escapes arguments client-side, so callers keep using
// ordinary $1 placeholders and remain safe from injection.
//
// The statement and description caches are disabled for the same reason: both
// assume a stable server connection, which transaction pooling does not give us.
func Open(cfg Config) (*sql.DB, error) {
	if cfg.ConnString == "" {
		return nil, fmt.Errorf("postgres: ConnString is required")
	}

	connConfig, err := pgx.ParseConfig(cfg.ConnString)
	if err != nil {
		return nil, fmt.Errorf("postgres: parse connection string: %w", err)
	}

	connConfig.DefaultQueryExecMode = pgx.QueryExecModeSimpleProtocol
	connConfig.StatementCacheCapacity = 0
	connConfig.DescriptionCacheCapacity = 0

	db := stdlib.OpenDB(*connConfig)
	db.SetMaxOpenConns(cfg.MaxOpenConns)
	db.SetMaxIdleConns(cfg.MaxIdleConns)
	db.SetConnMaxLifetime(cfg.ConnMaxLifetime)
	db.SetConnMaxIdleTime(cfg.ConnMaxIdleTime)

	if err := db.Ping(); err != nil {
		db.Close()
		return nil, fmt.Errorf("postgres: ping: %w", err)
	}

	return db, nil
}
