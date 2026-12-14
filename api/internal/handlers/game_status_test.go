package handlers

import "testing"

func TestNormalizeGameStatus(t *testing.T) {
	tests := []struct {
		in   string
		want string
	}{
		// Values clients used to send.
		{"final", statusFinal},
		{"live", statusLive},
		{"upcoming", statusUpcoming},

		// Values that come straight out of games.status.
		{"Final", statusFinal},
		{"Final/OT", statusFinal},
		{"Final/OT2", statusFinal},
		{"Final/OT3", statusFinal},
		{"Final/OT4", statusFinal},
		{"Final/OT5", statusFinal},
		{"Upcoming", statusUpcoming},
		{"Live", statusLive},

		// Tolerated noise.
		{"  Final/OT2  ", statusFinal},
		{"FINAL/OT", statusFinal},

		// Unrecognized.
		{"", ""},
		{"postponed", ""},
		{"Halftime", ""},
		{"1st Qtr", ""},
	}

	for _, tc := range tests {
		t.Run(tc.in, func(t *testing.T) {
			if got := normalizeGameStatus(tc.in); got != tc.want {
				t.Errorf("normalizeGameStatus(%q) = %q, want %q", tc.in, got, tc.want)
			}
		})
	}
}

// Every Final variant present in the database must reach the final branch, or
// those games silently lose their box score.
func TestNormalizeGameStatus_AllDatabaseFinalVariants(t *testing.T) {
	for _, s := range []string{"Final", "Final/OT", "Final/OT2", "Final/OT3", "Final/OT4", "Final/OT5"} {
		if got := normalizeGameStatus(s); got != statusFinal {
			t.Errorf("status %q normalized to %q, want %q", s, got, statusFinal)
		}
	}
}
