package live

import (
	"context"
	"log"
	"time"
)

// SeedFunc fetches games for the given date and seeds the Hub.
type SeedFunc func(ctx context.Context, date time.Time) error

// Seeder re-seeds the Hub each day at 3am Pacific, when the game date flips.
// The startup seed is done by main.
type Seeder struct {
	seedFn SeedFunc
}

func NewSeeder(seedFn SeedFunc) *Seeder {
	return &Seeder{seedFn: seedFn}
}

// Run seeds at each flip until ctx is cancelled.
func (s *Seeder) Run(ctx context.Context) {
	log.Println("[seeder] started")

	next := NextFlipTime()
	sleep := time.Until(next)
	log.Printf("[seeder] next flip at %s Pacific (in %s)", next.In(pacificLocation).Format("2006-01-02 3:04pm"), sleep.Round(time.Second))

	select {
	case <-ctx.Done():
		return
	case <-time.After(sleep):
	}

	s.seed(ctx)

	ticker := time.NewTicker(24 * time.Hour)
	defer ticker.Stop()

	for {
		select {
		case <-ctx.Done():
			log.Println("[seeder] stopped")
			return
		case <-ticker.C:
			s.seed(ctx)
		}
	}
}

func (s *Seeder) seed(ctx context.Context) {
	gameDate := CurrentGameDate()
	log.Printf("[seeder] seeding for game date %s", gameDate.Format("2006-01-02"))
	if err := s.seedFn(ctx, gameDate); err != nil {
		log.Printf("[seeder] seed failed: %v", err)
	}
}
