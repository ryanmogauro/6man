package handlers

import "strings"

// The three phases the game handlers branch on.
const (
	statusUpcoming = "upcoming"
	statusLive     = "live"
	statusFinal    = "final"
)

// normalizeGameStatus maps a status string to statusUpcoming, statusLive or
// statusFinal, returning "" if unrecognized. Any "Final..." variant, such as
// "Final/OT2", is final.
func normalizeGameStatus(status string) string {
	s := strings.ToLower(strings.TrimSpace(status))
	switch {
	case strings.HasPrefix(s, statusFinal):
		return statusFinal
	case s == statusLive:
		return statusLive
	case s == statusUpcoming:
		return statusUpcoming
	default:
		return ""
	}
}
