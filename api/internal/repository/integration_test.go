//go:build integration

// Integration tests run against the real database. They are excluded from the
// default `go test ./...` run and are enabled with:
//
//	go test -tags=integration ./internal/repository/...
//
// They require SUPABASE_STRING; if it is unset the suite skips rather than
// fails, so the tag can be enabled in CI before credentials are wired up.
package repository

import (
	"context"
	"database/sql"
	"fmt"
	"os"
	"sync"
	"testing"
	"time"

	"github.com/joho/godotenv"
	"github.com/ryanmogauro/6man/api/pkg/postgres"
)

var (
	testDB   *sql.DB
	dbOnce   sync.Once
	dbSkipMu sync.Mutex
)

func requireDB(t *testing.T) *sql.DB {
	t.Helper()
	dbOnce.Do(func() {
		_ = godotenv.Load("../../.env")
		if os.Getenv("SUPABASE_STRING") == "" {
			return
		}
		cfg, err := postgres.FromEnv()
		if err != nil {
			t.Fatalf("db config: %v", err)
		}
		db, err := postgres.Open(cfg)
		if err != nil {
			t.Fatalf("db open: %v", err)
		}
		testDB = db
	})
	dbSkipMu.Lock()
	defer dbSkipMu.Unlock()
	if testDB == nil {
		t.Skip("SUPABASE_STRING not set; skipping integration test")
	}
	return testDB
}

const (
	celtics = int64(1610612738)
	heat    = int64(1610612748)
)

// coachRank mirrors the SQL ordering so the test asserts on intent, not on the
// query text.
var coachRank = map[string]int{
	"Head Coach": 1, "Assistant Head Coach": 2, "Associate Head Coach": 3,
	"Lead Assistant Coach": 4, "Assistant Coach": 5,
	"Assistant Coach for Player Development": 6, "Advance Scout/Assistant Coach": 7,
	"Director of Athletic Development": 8, "Strength and Conditioning Coach": 9,
	"Assistant Coach Strength and Conditioning Coach": 10,
	"Trainer": 11, "Assistant Trainer": 12,
}

func TestGetTeamCoaches_OrderedBySeniority(t *testing.T) {
	repo := NewTeamRepository(nil, requireDB(t))

	// The 2002 Heat staff spans six tiers, the widest in the table.
	coaches, err := repo.GetTeamCoaches(heat, 20020)
	if err != nil {
		t.Fatalf("GetTeamCoaches: %v", err)
	}
	if len(coaches) < 5 {
		t.Fatalf("expected a full staff, got %d coaches", len(coaches))
	}

	prev := 0
	prevName := ""
	for _, c := range coaches {
		rank, known := coachRank[c.CoachType]
		if !known {
			rank = 99 // unlisted types sort last by design
		}
		if rank < prev {
			t.Errorf("out of order: %q (rank %d) came after rank %d", c.CoachType, rank, prev)
		}
		if rank == prev && prevName > c.CoachName {
			t.Errorf("within %q, %q came after %q; expected name order", c.CoachType, c.CoachName, prevName)
		}
		prev, prevName = rank, c.CoachName
	}

	if coaches[0].CoachType != "Head Coach" {
		t.Errorf("first entry is %q, want Head Coach", coaches[0].CoachType)
	}
}

func TestGetTeamCoaches_UnknownTeamReturnsEmptyNotNil(t *testing.T) {
	repo := NewTeamRepository(nil, requireDB(t))
	coaches, err := repo.GetTeamCoaches(0, 20240)
	if err != nil {
		t.Fatalf("GetTeamCoaches: %v", err)
	}
	if coaches == nil {
		t.Error("got nil slice; must be non-nil so it serializes as [] not null")
	}
	if len(coaches) != 0 {
		t.Errorf("got %d coaches for a nonexistent team", len(coaches))
	}
}

// Every coach_type present in the database must be covered by the ordering, or
// real staff silently falls into the ELSE 99 bucket.
func TestCoachTypeRank_CoversEveryValueInDatabase(t *testing.T) {
	db := requireDB(t)
	rows, err := db.Query(`SELECT DISTINCT coach_type FROM coach_history`)
	if err != nil {
		t.Fatalf("query: %v", err)
	}
	defer rows.Close()

	var uncovered []string
	for rows.Next() {
		var ct string
		if err := rows.Scan(&ct); err != nil {
			t.Fatalf("scan: %v", err)
		}
		if _, ok := coachRank[ct]; !ok {
			uncovered = append(uncovered, ct)
		}
	}
	if len(uncovered) > 0 {
		t.Errorf("coach_type values missing from the ordering: %v", uncovered)
	}
}

func TestGetDraftPicksBySeason(t *testing.T) {
	repo := NewTeamRepository(nil, requireDB(t))

	picks, err := repo.GetDraftPicksBySeason("2024")
	if err != nil {
		t.Fatalf("GetDraftPicksBySeason: %v", err)
	}
	if len(picks) == 0 {
		t.Fatal("expected 2024 draft picks")
	}
	if picks[0].OverallPick != 1 {
		t.Errorf("first pick is overall %d, want 1 (ordering broken)", picks[0].OverallPick)
	}
	for i, p := range picks {
		if p.Season != "2024" {
			t.Errorf("pick %d has season %q, want 2024", i, p.Season)
		}
		if p.Abbreviation == "" {
			t.Errorf("pick %d has no team abbreviation; the teams join failed", i)
		}
		if i > 0 && picks[i-1].OverallPick > p.OverallPick {
			t.Errorf("picks out of order at index %d", i)
		}
	}
}

func TestGetDraftPicksBySeason_PopulatesOrganization(t *testing.T) {
	repo := NewTeamRepository(nil, requireDB(t))

	picks, err := repo.GetDraftPicksBySeason("2024")
	if err != nil {
		t.Fatalf("GetDraftPicksBySeason: %v", err)
	}
	if len(picks) == 0 {
		t.Fatal("expected 2024 draft picks")
	}
	if picks[0].Organization == nil {
		t.Fatalf("pick 1 (%s) has no organization; the column was not selected", picks[0].PlayerName)
	}
	if *picks[0].Organization == "" {
		t.Error("pick 1 has an empty organization")
	}
}

func TestGetDraftPicksBySeason_UnknownSeasonIsEmpty(t *testing.T) {
	repo := NewTeamRepository(nil, requireDB(t))
	picks, err := repo.GetDraftPicksBySeason("1850")
	if err != nil {
		t.Fatalf("GetDraftPicksBySeason: %v", err)
	}
	if len(picks) != 0 {
		t.Errorf("got %d picks for a season with no draft", len(picks))
	}
}

// season is interpolated into a text predicate; hostile input must not execute.
func TestGetDraftPicksBySeason_InjectionSafe(t *testing.T) {
	repo := NewTeamRepository(nil, requireDB(t))
	db := requireDB(t)

	var before int
	if err := db.QueryRow(`SELECT COUNT(*) FROM draft_picks`).Scan(&before); err != nil {
		t.Fatalf("count: %v", err)
	}

	for _, hostile := range []string{
		"2024' OR '1'='1",
		"'; DROP TABLE draft_picks; --",
		"2024'); DELETE FROM draft_picks; --",
	} {
		picks, err := repo.GetDraftPicksBySeason(hostile)
		if err != nil {
			continue // a driver-level rejection is also acceptable
		}
		if len(picks) != 0 {
			t.Errorf("hostile input %q returned %d rows; predicate was not escaped", hostile, len(picks))
		}
	}

	var after int
	if err := db.QueryRow(`SELECT COUNT(*) FROM draft_picks`).Scan(&after); err != nil {
		t.Fatalf("count: %v", err)
	}
	if before != after {
		t.Fatalf("draft_picks row count changed from %d to %d", before, after)
	}
}

// GetTeamStandings returns a three-team window centred on the team, sliding
// inward at the edges. This walks every team in the league and recomputes the
// expected window independently of the SQL.
func TestGetTeamStandings_ReturnsConferenceNeighbours(t *testing.T) {
	db := requireDB(t)
	repo := NewTeamRepository(nil, db)

	type team struct {
		conference string
		rank       int
		id         int64
		abbr       string
	}

	rows, err := db.Query(`
		SELECT s.conference, s.playoff_rank, s.team_id, t.abbreviation
		FROM standings s
		JOIN teams t ON t.team_id = s.team_id
		WHERE s.season_id = 20250
		ORDER BY s.conference, s.playoff_rank`)
	if err != nil {
		t.Fatalf("query: %v", err)
	}
	var teams []team
	confSize := map[string]int{}
	for rows.Next() {
		var tm team
		if err := rows.Scan(&tm.conference, &tm.rank, &tm.id, &tm.abbr); err != nil {
			rows.Close()
			t.Fatalf("scan: %v", err)
		}
		teams = append(teams, tm)
		confSize[tm.conference]++
	}
	rows.Close()
	if len(teams) == 0 {
		t.Skip("no standings rows for season 20250")
	}

	for _, tm := range teams {
		t.Run(tm.conference+"-"+tm.abbr, func(t *testing.T) {
			got, err := repo.GetTeamStandings(tm.id)
			if err != nil {
				t.Fatalf("GetTeamStandings: %v", err)
			}

			// Independent expectation: window of 3 clamped to the conference.
			n := confSize[tm.conference]
			lo := tm.rank - 1
			if lo > n-standingsNeighbourCount+1 {
				lo = n - standingsNeighbourCount + 1
			}
			if lo < 1 {
				lo = 1
			}
			var want []int
			for r := lo; r < lo+standingsNeighbourCount && r <= n; r++ {
				want = append(want, r)
			}

			if len(got) != len(want) {
				t.Fatalf("got %d rows, want %d", len(got), len(want))
			}

			foundTarget := false
			for i, s := range got {
				if s.PlayoffRank != want[i] {
					t.Errorf("row %d has rank %d, want %d", i, s.PlayoffRank, want[i])
				}
				if s.Conference != tm.conference {
					t.Errorf("row %d is in conference %q, want %q", i, s.Conference, tm.conference)
				}
				if s.Abbreviation == "" {
					t.Errorf("row %d has no abbreviation; the teams join failed", i)
				}
				if s.TeamID == tm.id {
					foundTarget = true
				}
			}
			if !foundTarget {
				t.Errorf("window %v does not contain the requested team (rank %d)", want, tm.rank)
			}
		})
	}
}

// The edges are the whole point of the clamp: the window slides inward instead
// of shrinking or running off the end.
func TestGetTeamStandings_EdgesSlideInward(t *testing.T) {
	db := requireDB(t)
	repo := NewTeamRepository(nil, db)

	for _, tc := range []struct {
		name string
		rank int
	}{
		{"first place", 1},
		{"last place", 0}, // resolved to MAX(playoff_rank) below
	} {
		t.Run(tc.name, func(t *testing.T) {
			var teamID int64
			var wantFirst int
			if tc.rank == 1 {
				err := db.QueryRow(`
					SELECT team_id FROM standings
					WHERE season_id = 20250 AND conference = 'East' AND playoff_rank = 1`).Scan(&teamID)
				if err != nil {
					t.Skipf("no first-place team: %v", err)
				}
				wantFirst = 1
			} else {
				var maxRank int
				err := db.QueryRow(`
					SELECT team_id, playoff_rank FROM standings
					WHERE season_id = 20250 AND conference = 'East'
					ORDER BY playoff_rank DESC LIMIT 1`).Scan(&teamID, &maxRank)
				if err != nil {
					t.Skipf("no last-place team: %v", err)
				}
				wantFirst = maxRank - standingsNeighbourCount + 1
			}

			got, err := repo.GetTeamStandings(teamID)
			if err != nil {
				t.Fatalf("GetTeamStandings: %v", err)
			}
			if len(got) != standingsNeighbourCount {
				t.Fatalf("got %d rows, want %d — the window shrank instead of sliding",
					len(got), standingsNeighbourCount)
			}
			if got[0].PlayoffRank != wantFirst {
				t.Errorf("window starts at rank %d, want %d", got[0].PlayoffRank, wantFirst)
			}
		})
	}
}

func TestGetTeamStandings_UnknownTeamIsEmptyNotNil(t *testing.T) {
	repo := NewTeamRepository(nil, requireDB(t))
	got, err := repo.GetTeamStandings(0)
	if err != nil {
		t.Fatalf("GetTeamStandings: %v", err)
	}
	if got == nil {
		t.Error("got nil slice; must be non-nil so it serializes as [] not null")
	}
	if len(got) != 0 {
		t.Errorf("got %d rows for a nonexistent team", len(got))
	}
}

func TestGetTeamAwards(t *testing.T) {
	repo := NewTeamRepository(nil, requireDB(t))

	awards, err := repo.GetTeamAwards(celtics)
	if err != nil {
		t.Fatalf("GetTeamAwards: %v", err)
	}
	if len(awards) == 0 {
		t.Fatal("expected Celtics awards")
	}
	for i, a := range awards {
		switch a.AwardType {
		case "Finals", "Conference", "Division":
		default:
			t.Errorf("award %d has unexpected type %q", i, a.AwardType)
		}
		if i > 0 && awards[i-1].YearAwarded < a.YearAwarded {
			t.Errorf("awards not in descending year order at index %d", i)
		}
	}
}

// Concurrent queries with differing parameter counts must not collide on the
// transaction pooler.
func TestConcurrentQueries_NoPreparedStatementCollision(t *testing.T) {
	db := requireDB(t)
	repo := NewTeamRepository(nil, db)

	const rounds = 25
	var mu sync.Mutex
	var failures []string

	record := func(label string, err error) {
		if err == nil {
			return
		}
		mu.Lock()
		defer mu.Unlock()
		failures = append(failures, label+": "+err.Error())
	}

	var wg sync.WaitGroup
	for i := 0; i < rounds; i++ {
		wg.Add(3)
		go func() { // 1 bind parameter
			defer wg.Done()
			_, err := repo.GetTeamAwards(celtics)
			record("awards(1 param)", err)
		}()
		go func() { // 2 bind parameters
			defer wg.Done()
			_, err := repo.GetTeamCoaches(celtics, 20240)
			record("coaches(2 params)", err)
		}()
		go func() { // 1 bind parameter, text valued
			defer wg.Done()
			_, err := repo.GetDraftPicksBySeason("2024")
			record("draft(1 text param)", err)
		}()
	}
	wg.Wait()

	if len(failures) > 0 {
		t.Fatalf("%d/%d concurrent queries failed; first few:\n  %v",
			len(failures), rounds*3, failures[:min(3, len(failures))])
	}
}

func min(a, b int) int {
	if a < b {
		return a
	}
	return b
}

// --- GetGameTeamStats -------------------------------------------------------

// gameWithPlayerLogs returns the most recent game the logs have reached, which
// is the only kind of game whose box stats are non-empty.
func gameWithPlayerLogs(t *testing.T, db *sql.DB) int64 {
	t.Helper()
	var id int64
	err := db.QueryRow(`
		SELECT g.game_id FROM games g
		WHERE EXISTS (SELECT 1 FROM player_game_logs l WHERE l.game_id = g.game_id)
		ORDER BY g.game_date DESC LIMIT 1`).Scan(&id)
	if err != nil {
		t.Fatalf("finding a game with player logs: %v", err)
	}
	return id
}

// The totals are summed in SQL, so this re-adds the same rows in Go rather than
// checking a SUM against itself.
func TestGetGameTeamStats_SumsPlayerLogsPerTeam(t *testing.T) {
	db := requireDB(t)
	repo := NewGameRepository(nil, db)
	gameID := gameWithPlayerLogs(t, db)

	stats, err := repo.GetGameTeamStats(context.Background(), gameID)
	if err != nil {
		t.Fatalf("GetGameTeamStats: %v", err)
	}
	if stats == nil {
		t.Fatalf("game %d exists but returned nil", gameID)
	}
	if !stats.HasBoxStats() {
		t.Fatalf("game %d has player logs but no box stats", gameID)
	}

	type tally struct{ pts, reb, ast, fgm, fga, players int }
	want := map[int64]*tally{}

	rows, err := db.Query(`
		SELECT team_id::bigint, COALESCE(pts, 0), COALESCE(reb, 0),
		       COALESCE(ast, 0), COALESCE(fgm, 0), COALESCE(fga, 0)
		FROM player_game_logs WHERE game_id = $1`, gameID)
	if err != nil {
		t.Fatalf("reading player logs: %v", err)
	}
	defer rows.Close()
	for rows.Next() {
		var teamID int64
		var pts, reb, ast, fgm, fga int
		if err := rows.Scan(&teamID, &pts, &reb, &ast, &fgm, &fga); err != nil {
			t.Fatalf("scan: %v", err)
		}
		if want[teamID] == nil {
			want[teamID] = &tally{}
		}
		side := want[teamID]
		side.pts += pts
		side.reb += reb
		side.ast += ast
		side.fgm += fgm
		side.fga += fga
		side.players++
	}
	if err := rows.Err(); err != nil {
		t.Fatalf("rows: %v", err)
	}

	sides := []struct {
		label  string
		teamID int64
		got    tally
	}{
		{"home", stats.HomeTeamID, tally{
			stats.Home.Points, stats.Home.Rebounds, stats.Home.Assists,
			stats.Home.FieldGoalsMade, stats.Home.FieldGoalsAtt, stats.Home.PlayersRecorded}},
		{"away", stats.AwayTeamID, tally{
			stats.Away.Points, stats.Away.Rebounds, stats.Away.Assists,
			stats.Away.FieldGoalsMade, stats.Away.FieldGoalsAtt, stats.Away.PlayersRecorded}},
	}
	for _, side := range sides {
		exp := want[side.teamID]
		if exp == nil {
			t.Errorf("%s team %d has no player logs for game %d", side.label, side.teamID, gameID)
			continue
		}
		if side.got != *exp {
			t.Errorf("%s totals for game %d: got %+v, recomputed %+v",
				side.label, gameID, side.got, *exp)
		}
	}
}

// A sum above the official score means the logs hold duplicate rows; a sum
// below it is normal while a game's logs are still landing, and is what
// BoxStatsPartial reports.
func TestGetGameTeamStats_SummedPointsNeverExceedOfficial(t *testing.T) {
	db := requireDB(t)
	repo := NewGameRepository(nil, db)

	rows, err := db.Query(`
		SELECT g.game_id FROM games g
		WHERE g.home_score IS NOT NULL AND g.away_score IS NOT NULL
		  AND EXISTS (SELECT 1 FROM player_game_logs l WHERE l.game_id = g.game_id)
		ORDER BY g.game_date DESC LIMIT 25`)
	if err != nil {
		t.Fatalf("listing games: %v", err)
	}
	defer rows.Close()

	var ids []int64
	for rows.Next() {
		var id int64
		if err := rows.Scan(&id); err != nil {
			t.Fatalf("scan: %v", err)
		}
		ids = append(ids, id)
	}
	if len(ids) == 0 {
		t.Skip("no scored games with player logs")
	}

	for _, id := range ids {
		stats, err := repo.GetGameTeamStats(context.Background(), id)
		if err != nil {
			t.Fatalf("GetGameTeamStats(%d): %v", id, err)
		}
		if !stats.HasBoxStats() {
			continue
		}
		if stats.Home.Points > *stats.HomeScore || stats.Away.Points > *stats.AwayScore {
			t.Errorf("game %d: summed %d-%d exceeds official %d-%d",
				id, stats.Home.Points, stats.Away.Points, *stats.HomeScore, *stats.AwayScore)
		}
		disagrees := stats.Home.Points != *stats.HomeScore || stats.Away.Points != *stats.AwayScore
		if disagrees && !stats.BoxStatsPartial {
			t.Errorf("game %d: summed %d-%d differs from official %d-%d but is not flagged partial",
				id, stats.Home.Points, stats.Away.Points, *stats.HomeScore, *stats.AwayScore)
		}
	}
}

// A game with no logs yet must still describe itself, so the client can draw an
// empty state instead of treating the response as a failure.
func TestGetGameTeamStats_GameWithoutLogsHasNoHalves(t *testing.T) {
	db := requireDB(t)
	repo := NewGameRepository(nil, db)

	var id int64
	err := db.QueryRow(`
		SELECT g.game_id FROM games g
		WHERE g.season_id >= $1
		  AND NOT EXISTS (SELECT 1 FROM player_game_logs l WHERE l.game_id = g.game_id)
		ORDER BY g.game_date ASC LIMIT 1`, firstTipOffSeason).Scan(&id)
	if err == sql.ErrNoRows {
		t.Skip("every game in the newest seasons already has logs")
	}
	if err != nil {
		t.Fatalf("finding a game without logs: %v", err)
	}

	stats, err := repo.GetGameTeamStats(context.Background(), id)
	if err != nil {
		t.Fatalf("GetGameTeamStats: %v", err)
	}
	if stats == nil {
		t.Fatalf("game %d exists but returned nil", id)
	}
	if stats.HomeTeamID == 0 || stats.AwayTeamID == 0 {
		t.Errorf("game %d: teams not populated (%d vs %d)", id, stats.HomeTeamID, stats.AwayTeamID)
	}
	if stats.HasBoxStats() {
		t.Errorf("game %d has no player logs but reported box stats", id)
	}
	if stats.BoxStatsPartial {
		t.Errorf("game %d has no box stats, so partial is meaningless and must stay false", id)
	}
}

// Nil, not an error, so the handler answers 404 rather than 500.
func TestGetGameTeamStats_UnknownGameIsNil(t *testing.T) {
	repo := NewGameRepository(nil, requireDB(t))

	stats, err := repo.GetGameTeamStats(context.Background(), 1)
	if err != nil {
		t.Fatalf("GetGameTeamStats: %v", err)
	}
	if stats != nil {
		t.Errorf("got %+v for a nonexistent game; want nil", stats)
	}
}

// The API serves advanced stats all-or-nothing, so a game holding a row for one
// team and not the other would show nothing at all.
func TestTeamStatsAdvanced_RowsComeInPairs(t *testing.T) {
	db := requireDB(t)

	rows, err := db.Query(`
		SELECT game_id, COUNT(DISTINCT team_id)
		FROM team_stats_advanced
		GROUP BY game_id
		HAVING COUNT(DISTINCT team_id) <> 2
		ORDER BY game_id
		LIMIT 10`)
	if err != nil {
		t.Fatalf("query: %v", err)
	}
	defer rows.Close()

	var lopsided []string
	for rows.Next() {
		var id int64
		var teams int
		if err := rows.Scan(&id, &teams); err != nil {
			t.Fatalf("scan: %v", err)
		}
		lopsided = append(lopsided, fmt.Sprintf("game %d has %d team rows", id, teams))
	}
	if len(lopsided) > 0 {
		t.Errorf("advanced stats are not paired: %v", lopsided)
	}
}

// --- logicalGameDateExpr ----------------------------------------------------

// From firstTipOffSeason onward the bucket reads game_date in Eastern, which is
// only right while every row in those seasons holds a real tip-off: a
// midnight-UTC placeholder would land a day early, and an 8:00 PM ET tip is
// stored as the same instant, so the two cannot be told apart from game_date.
// game_metadata.date_string records the true Eastern day independently, so it
// can police the assumption as new schedule rows arrive.
func TestLogicalGameDateExpr_MatchesStoredDateString(t *testing.T) {
	db := requireDB(t)

	rows, err := db.Query(`
		SELECT g.game_id, `+logicalGameDateExpr+` AS bucketed, m.date_string
		FROM games g
		JOIN game_metadata m ON m.game_id = g.game_id
		WHERE g.season_id >= $1
		  AND m.date_string IS NOT NULL`, firstTipOffSeason)
	if err != nil {
		t.Fatalf("query: %v", err)
	}
	defer rows.Close()

	var checked int
	var mismatches []string
	for rows.Next() {
		var id int64
		var bucketed time.Time
		var dateString string
		if err := rows.Scan(&id, &bucketed, &dateString); err != nil {
			t.Fatalf("scan: %v", err)
		}
		checked++
		if got := bucketed.Format("Mon, Jan 2, 2006"); got != dateString {
			if len(mismatches) < 10 {
				mismatches = append(mismatches,
					fmt.Sprintf("game %d bucketed %s, metadata says %s", id, got, dateString))
			}
		}
	}
	if err := rows.Err(); err != nil {
		t.Fatalf("rows: %v", err)
	}
	if checked == 0 {
		t.Skip("no games with a date_string in the tip-off seasons")
	}
	if len(mismatches) > 0 {
		t.Errorf("%d of %d games bucket to the wrong day; first few: %v",
			len(mismatches), checked, mismatches)
	}
}
