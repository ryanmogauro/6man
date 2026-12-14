//go:build integration

package repository

import (
	"testing"
	"time"

	"github.com/ryanmogauro/6man/api/internal/models"
)

func teamOverviewRepo(t *testing.T) *TeamRepository {
	t.Helper()
	return NewTeamRepository(nil, requireDB(t))
}

// currentNBATeamCount is how many franchises are playing now.
const currentNBATeamCount = 30

// currentTeamIDs returns the active franchises. The teams table also holds
// defunct franchises and pseudo-teams, which have no conference.
func currentTeamIDs(t *testing.T) []int64 {
	t.Helper()
	rows, err := requireDB(t).Query(
		`SELECT team_id FROM teams WHERE conference IS NOT NULL ORDER BY team_id`)
	if err != nil {
		t.Fatalf("list teams: %v", err)
	}
	defer rows.Close()

	var ids []int64
	for rows.Next() {
		var id int64
		if err := rows.Scan(&id); err != nil {
			t.Fatalf("scan team_id: %v", err)
		}
		ids = append(ids, id)
	}
	if err := rows.Err(); err != nil {
		t.Fatalf("rows: %v", err)
	}
	// Asserted rather than assumed: if the conference column stops marking the
	// active franchises, these tests would quietly start covering the wrong set.
	if len(ids) != currentNBATeamCount {
		t.Fatalf("got %d active teams, want %d", len(ids), currentNBATeamCount)
	}
	return ids
}

// GetNextGame must never serve a finished or long-past game as the current
// one; a row can be left stuck on 'Live' if the poller stops mid-game.
func TestGetNextGame_NeverServesAStaleGame(t *testing.T) {
	repo := teamOverviewRepo(t)
	cutoff := time.Now().Add(-LiveGameLookbehind)

	served := 0
	for _, id := range currentTeamIDs(t) {
		game, err := repo.GetNextGame(id)
		if err != nil {
			t.Fatalf("GetNextGame(%d): %v", id, err)
		}
		if game == nil {
			continue // no game in progress and none scheduled; a real state
		}
		served++

		if game.GameDate.Before(cutoff) {
			t.Errorf("team %d: served game %d from %s, older than the %s lookbehind",
				id, game.GameID, game.GameDate, LiveGameLookbehind)
		}
		if game.Status != "Live" && game.Status != "Upcoming" {
			t.Errorf("team %d: served game %d with status %q, want Live or Upcoming",
				id, game.GameID, game.Status)
		}
		if game.IsLive != (game.Status == "Live") {
			t.Errorf("team %d: is_live=%v disagrees with status %q",
				id, game.IsLive, game.Status)
		}
		if game.HomeTeamID != id && game.AwayTeamID != id {
			t.Errorf("team %d: served game %d between %d and %d, neither is the team",
				id, game.GameID, game.HomeTeamID, game.AwayTeamID)
		}
		if game.IsHome != (game.HomeTeamID == id) {
			t.Errorf("team %d: is_home=%v but home_team_id=%d",
				id, game.IsHome, game.HomeTeamID)
		}
		if game.HomeTeamAbbr == "" || game.AwayTeamAbbr == "" {
			t.Errorf("team %d: game %d is missing a team abbreviation", id, game.GameID)
		}
	}

	if served == 0 {
		t.Error("no team has a current or upcoming game; the schedule is likely not loaded")
	}
}

// A scheduled game carries no score. Returning 0 instead of null would render
// as a 0-0 tie, which is exactly how the stale rows above present themselves.
func TestGetNextGame_ScheduledGameHasNoScore(t *testing.T) {
	repo := teamOverviewRepo(t)

	checked := 0
	for _, id := range currentTeamIDs(t) {
		game, err := repo.GetNextGame(id)
		if err != nil {
			t.Fatalf("GetNextGame(%d): %v", id, err)
		}
		if game == nil || game.IsLive {
			continue
		}
		checked++
		if game.HomeScore != nil || game.AwayScore != nil {
			t.Errorf("team %d: scheduled game %d already has a score (%v-%v)",
				id, game.GameID, game.HomeScore, game.AwayScore)
		}
		if game.Period != nil {
			t.Errorf("team %d: scheduled game %d already has period %v",
				id, game.GameID, *game.Period)
		}
	}
	if checked == 0 {
		t.Skip("no scheduled games to check")
	}
}

// Every team should field a top-three, the rows should be ordered, and the
// averages should be in ranges that catch a wrong divisor or a double count.
func TestGetTopPlayersBySixMan_RanksEveryTeam(t *testing.T) {
	repo := teamOverviewRepo(t)
	season := repo.GetCurrentSeasonID()

	for _, id := range currentTeamIDs(t) {
		players, err := repo.GetTopPlayersBySixMan(id, season, 3)
		if err != nil {
			t.Fatalf("GetTopPlayersBySixMan(%d, %d): %v", id, season, err)
		}
		if len(players) == 0 {
			t.Errorf("team %d has no rated players in season %d", id, season)
			continue
		}
		if len(players) > 3 {
			t.Errorf("team %d returned %d players, limit was 3", id, len(players))
		}

		for i, p := range players {
			if p.PlayerID == 0 {
				t.Errorf("team %d row %d has no player_id", id, i)
			}
			// Some players have only full_name set, so building names from parts fails.
			if p.FullName == "" {
				t.Errorf("team %d row %d (player %d) has an empty full_name",
					id, i, p.PlayerID)
			}
			if p.GamesPlayed <= 0 {
				t.Errorf("team %d row %d (%s) covers %d games",
					id, i, p.FullName, p.GamesPlayed)
			}
			// The rating is defined on 2.0-10.0; anything outside means the
			// average is being taken over the wrong rows.
			if p.AvgSixManRating < 2 || p.AvgSixManRating > 10 {
				t.Errorf("team %d row %d (%s): 6man %.2f is outside 2.0-10.0",
					id, i, p.FullName, p.AvgSixManRating)
			}
			if p.PPG < 0 || p.PPG > 60 {
				t.Errorf("team %d row %d (%s): ppg %.1f is implausible",
					id, i, p.FullName, p.PPG)
			}
			if p.APG < 0 || p.APG > 20 || p.RPG < 0 || p.RPG > 25 {
				t.Errorf("team %d row %d (%s): apg %.1f rpg %.1f is implausible",
					id, i, p.FullName, p.APG, p.RPG)
			}
			if i > 0 && players[i-1].AvgSixManRating < p.AvgSixManRating {
				t.Errorf("team %d: row %d (%.2f) outranks row %d (%.2f)",
					id, i, p.AvgSixManRating, i-1, players[i-1].AvgSixManRating)
			}
		}
	}
}

// The same request twice must return the same three players in the same order.
// Ratings tie often at two decimal places, so without the games_played and
// name tie-breaks the block would reshuffle between two identical requests.
func TestGetTopPlayersBySixMan_IsDeterministic(t *testing.T) {
	repo := teamOverviewRepo(t)
	season := repo.GetCurrentSeasonID()

	for _, id := range currentTeamIDs(t) {
		first, err := repo.GetTopPlayersBySixMan(id, season, 3)
		if err != nil {
			t.Fatalf("GetTopPlayersBySixMan(%d): %v", id, err)
		}
		second, err := repo.GetTopPlayersBySixMan(id, season, 3)
		if err != nil {
			t.Fatalf("GetTopPlayersBySixMan(%d) second call: %v", id, err)
		}
		if len(first) != len(second) {
			t.Errorf("team %d: %d players then %d", id, len(first), len(second))
			continue
		}
		for i := range first {
			if first[i].PlayerID != second[i].PlayerID {
				t.Errorf("team %d row %d: %s then %s",
					id, i, first[i].FullName, second[i].FullName)
			}
		}
	}
}

// A player traded mid-season must be measured on the games he played for this
// team, not on a season total earned partly elsewhere. Averaging the logs
// filtered by team_id is what guarantees that, so the games counted here must
// never exceed the games the team itself has played.
func TestGetTopPlayersBySixMan_CountsOnlyThisTeamsGames(t *testing.T) {
	repo := teamOverviewRepo(t)
	season := repo.GetCurrentSeasonID()
	db := requireDB(t)

	for _, id := range currentTeamIDs(t) {
		var teamGames int
		err := db.QueryRow(`
			SELECT COUNT(*) FROM games
			WHERE season_id = $1 AND status LIKE 'Final%'
			  AND (home_team_id = $2 OR away_team_id = $2)`, season, id).Scan(&teamGames)
		if err != nil {
			t.Fatalf("count games for %d: %v", id, err)
		}

		players, err := repo.GetTopPlayersBySixMan(id, season, 3)
		if err != nil {
			t.Fatalf("GetTopPlayersBySixMan(%d): %v", id, err)
		}
		for _, p := range players {
			if p.GamesPlayed > teamGames {
				t.Errorf("team %d: %s credited with %d games but the team has played %d",
					id, p.FullName, p.GamesPlayed, teamGames)
			}
		}
	}
}

// Guards the limit argument, which the handler supplies from topPlayerCount.
func TestGetTopPlayersBySixMan_RespectsLimit(t *testing.T) {
	repo := teamOverviewRepo(t)
	season := repo.GetCurrentSeasonID()
	const nuggets = 1610612743

	var previous []models.TeamTopPlayer
	for _, limit := range []int{1, 2, 5} {
		players, err := repo.GetTopPlayersBySixMan(nuggets, season, limit)
		if err != nil {
			t.Fatalf("limit %d: %v", limit, err)
		}
		if len(players) > limit {
			t.Errorf("limit %d returned %d rows", limit, len(players))
		}
		// A larger limit must extend the same ranking, not reorder it.
		for i := range previous {
			if i < len(players) && players[i].PlayerID != previous[i].PlayerID {
				t.Errorf("limit %d row %d is %s, was %s at the smaller limit",
					limit, i, players[i].FullName, previous[i].FullName)
			}
		}
		previous = players
	}
}
