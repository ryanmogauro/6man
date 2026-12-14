package live

import (
	"time"
)

var pacificLocation = func() *time.Location {
	loc, err := time.LoadLocation("America/Los_Angeles")
	if err != nil {
		// Fallback to fixed UTC-8 if tz database unavailable.
		loc = time.FixedZone("PST", -8*60*60)
	}
	return loc
}()

// CurrentGameDate returns the logical NBA game date, which flips at 3am Pacific
// rather than midnight so late games stay on the previous day's slate.
func CurrentGameDate() time.Time {
	now := time.Now().In(pacificLocation)
	if now.Hour() < 3 {
		now = now.AddDate(0, 0, -1)
	}
	y, m, d := now.Date()
	return time.Date(y, m, d, 0, 0, 0, 0, time.UTC)
}

// NextFlipTime returns the next 3am Pacific moment — when the game date
// will next advance. Used by the Seeder to schedule its wake-up.
func NextFlipTime() time.Time {
	now := time.Now().In(pacificLocation)
	flip := time.Date(now.Year(), now.Month(), now.Day(), 3, 0, 0, 0, pacificLocation)
	if !now.Before(flip) {
		flip = flip.AddDate(0, 0, 1)
	}
	return flip
}
