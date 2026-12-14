package live

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log"
	"net/http"
	"strings"
	"time"
)

const (
	bdlLiveBoxScoreURL = "https://api.balldontlie.io/v1/box_scores/live"
	gamePollInterval   = 3 * time.Second
)

// GamePoller fetches live box scores from BDL every 3 seconds and sends them
// to the Hub.
type GamePoller struct {
	apiKey   string
	mappings *IDMappings
	hub      *Hub
	client   *http.Client
}

// NewGamePoller creates a GamePoller. hub and mappings must be non-nil.
func NewGamePoller(apiKey string, mappings *IDMappings, hub *Hub) *GamePoller {
	return &GamePoller{
		apiKey:   apiKey,
		mappings: mappings,
		hub:      hub,
		client:   &http.Client{Timeout: 8 * time.Second},
	}
}

// Run polls until ctx is cancelled.
func (p *GamePoller) Run(ctx context.Context) {
	ticker := time.NewTicker(gamePollInterval)
	defer ticker.Stop()

	log.Println("[game_poller] started, polling every", gamePollInterval)

	for {
		select {
		case <-ctx.Done():
			log.Println("[game_poller] stopped")
			return
		case <-ticker.C:
			games, err := p.fetchAndMap(ctx)
			if err != nil {
				log.Printf("[game_poller] error: %v", err)
				continue
			}

			if len(games) == 0 {
				// Nothing live; the Hub keeps its previous state.
				continue
			}

			// Drop the tick if the Hub is busy; the next one carries fresher data.
			select {
			case p.hub.gameUpdates <- games:
			default:
				log.Println("[game_poller] hub channel full, dropping tick")
			}
		}
	}
}

// fetchAndMap fetches live box scores and maps them to internal IDs and statuses.
func (p *GamePoller) fetchAndMap(ctx context.Context) ([]MappedGame, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, bdlLiveBoxScoreURL, nil)
	if err != nil {
		return nil, fmt.Errorf("building request: %w", err)
	}
	req.Header.Set("Authorization", p.apiKey)

	resp, err := p.client.Do(req)
	if err != nil {
		return nil, fmt.Errorf("http request: %w", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		body, _ := io.ReadAll(resp.Body)
		return nil, fmt.Errorf("BDL returned %d: %s", resp.StatusCode, string(body))
	}

	var result BDLBoxScoreResponse
	if err := json.NewDecoder(resp.Body).Decode(&result); err != nil {
		return nil, fmt.Errorf("decoding response: %w", err)
	}

	mapped := make([]MappedGame, 0, len(result.Data))
	for i := range result.Data {
		g := mapBDLBoxScore(&result.Data[i], p.mappings)
		mapped = append(mapped, g)
	}

	return mapped, nil
}

// mapBDLBoxScore translates one BDL box score. Unmapped players are skipped.
func mapBDLBoxScore(b *BDLBoxScore, m *IDMappings) MappedGame {
	gameID := m.GameID(b.ID)
	homeTeamID := m.TeamID(b.HomeTeam.ID)
	awayTeamID := m.TeamID(b.VisitorTeam.ID)
	status := normalizeBDLStatus(b.Status)

	game := MappedGame{
		GameID:     gameID,
		BDLGameID:  b.ID,
		HomeTeamID: homeTeamID,
		AwayTeamID: awayTeamID,
		HomeScore:  b.HomeTeamScore,
		AwayScore:  b.VisitorTeamScore,
		Period:     b.Period,
		Clock:      b.Time,
		Status:     status,
		BDLStatus:  b.Status,
		LineScore:  extractLineScore(b),
		RawBDL:     b,
	}

	if status == StatusLive {
		game.HomePlayers = extractPlayerStats(b.HomeTeam, homeTeamID, m)
		game.AwayPlayers = extractPlayerStats(b.VisitorTeam, awayTeamID, m)
	}

	return game
}

// normalizeBDLStatus maps BDL's status string to a GameStatus. Quarter and
// halftime labels are Live; anything else except "Final" (typically an ISO
// datetime) is Upcoming.
func normalizeBDLStatus(raw string) GameStatus {
	switch {
	case raw == "Final":
		return StatusFinal
	case strings.Contains(raw, "Qtr"),
		strings.Contains(raw, "End"),
		strings.Contains(raw, "Halftime"),
		strings.Contains(raw, "Half"):
		return StatusLive
	default:
		return StatusUpcoming
	}
}

// extractLineScore leaves periods that have not been reached as nil.
func extractLineScore(b *BDLBoxScore) LiveLineScore {
	p := b.Period

	nilIfNotReached := func(val *int, minPeriod int) *int {
		if p >= minPeriod {
			return val
		}
		return nil
	}

	hTotal := b.HomeTeamScore
	aTotal := b.VisitorTeamScore

	return LiveLineScore{
		HQ1:    nilIfNotReached(b.HomeQ1, 1),
		HQ2:    nilIfNotReached(b.HomeQ2, 2),
		HQ3:    nilIfNotReached(b.HomeQ3, 3),
		HQ4:    nilIfNotReached(b.HomeQ4, 4),
		HOT1:   nilIfNotReached(b.HomeOT1, 5),
		HOT2:   nilIfNotReached(b.HomeOT2, 6),
		HOT3:   nilIfNotReached(b.HomeOT3, 7),
		HOT4:   nilIfNotReached(b.HomeOT4, 8),
		HTotal: &hTotal,

		AQ1:    nilIfNotReached(b.VisitorQ1, 1),
		AQ2:    nilIfNotReached(b.VisitorQ2, 2),
		AQ3:    nilIfNotReached(b.VisitorQ3, 3),
		AQ4:    nilIfNotReached(b.VisitorQ4, 4),
		AOT1:   nilIfNotReached(b.VisitorOT1, 5),
		AOT2:   nilIfNotReached(b.VisitorOT2, 6),
		AOT3:   nilIfNotReached(b.VisitorOT3, 7),
		AOT4:   nilIfNotReached(b.VisitorOT4, 8),
		ATotal: &aTotal,
	}
}

// extractPlayerStats skips players with no ID mapping.
func extractPlayerStats(team BDLTeamBoxScore, yourTeamID int, m *IDMappings) []LivePlayerStat {
	stats := make([]LivePlayerStat, 0, len(team.Players))

	for _, p := range team.Players {
		yourPlayerID := m.PlayerID(p.Player.ID)
		if yourPlayerID == 0 {
			log.Printf("[game_poller] no mapping for BDL player %d (%s %s), skipping",
				p.Player.ID, p.Player.FirstName, p.Player.LastName)
			continue
		}

		var minInt *int
		if p.Min != nil && *p.Min != "" {
			v := parseMinutes(*p.Min)
			minInt = &v
		}

		stats = append(stats, LivePlayerStat{
			PlayerID:  yourPlayerID,
			TeamID:    yourTeamID,
			Min:       minInt,
			FGM:       p.FGM,
			FGA:       p.FGA,
			FGPct:     p.FGPct,
			FG3M:      p.FG3M,
			FG3A:      p.FG3A,
			FG3Pct:    p.FG3Pct,
			FTM:       p.FTM,
			FTA:       p.FTA,
			FTPct:     p.FTPct,
			OREB:      p.OREB,
			DREB:      p.DREB,
			REB:       p.REB,
			AST:       p.AST,
			STL:       p.STL,
			BLK:       p.BLK,
			TOV:       p.TOV,
			PF:        p.PF,
			PTS:       p.PTS,
			PlusMinus: p.PlusMinus,
		})
	}

	return stats
}

// parseMinutes converts BDL's minutes string, such as "17", to an integer.
func parseMinutes(s string) int {
	s = strings.TrimSpace(s)
	var v int
	fmt.Sscanf(s, "%d", &v)
	return v
}
