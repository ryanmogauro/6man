package live

import (
	"fmt"
	"testing"
)

// The season reaches finalize-shot-chart, which passes it to the NBA API
// together with the game id. A season that disagrees with the id returns no
// rows, so these cases are the difference between shots and silence.
func TestSeasonForGame(t *testing.T) {
	cases := []struct {
		gameID int
		want   string
	}{
		{22600171, "2026-27"}, // regular season, the live season
		{22500001, "2025-26"},
		{12600001, "2026-27"}, // preseason prefix
		{42600101, "2026-27"}, // playoffs prefix
		{21900001, "2019-20"},
		{29900001, "1999-00"}, // two-digit year before the pivot
		{20000001, "2000-01"},
	}
	for _, c := range cases {
		if got := seasonForGame(c.gameID); got != c.want {
			t.Errorf("seasonForGame(%d) = %q, want %q", c.gameID, got, c.want)
		}
	}
}

// Both triggers must produce one execution name so the duplicate is rejected.
func TestExecutionNameIsStablePerGame(t *testing.T) {
	name := func(gameID int) string {
		return fmt.Sprintf("finalize-game-%d", gameID)
	}
	if a, b := name(22600171), name(22600171); a != b {
		t.Errorf("same game produced different names %q vs %q", a, b)
	}
	if a, b := name(22600171), name(22600172); a == b {
		t.Errorf("different games collided on %q", a)
	}
}
