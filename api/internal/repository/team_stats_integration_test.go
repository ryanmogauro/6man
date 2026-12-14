//go:build integration

package repository

import (
	"errors"
	"math"
	"testing"

	"github.com/ryanmogauro/6man/api/internal/models"
)

const currentStatsYear = 2026

func teamStatsRepo(t *testing.T) *StatsRepository {
	t.Helper()
	return NewStatsRepository(nil, requireDB(t))
}

func TestGetTeamStatRankings_EveryCategoryRanks(t *testing.T) {
	repo := teamStatsRepo(t)

	for _, key := range repo.TeamStatKeys() {
		t.Run(key, func(t *testing.T) {
			rankings, err := repo.GetTeamStatRankings(currentStatsYear, key)
			if err != nil {
				t.Fatalf("GetTeamStatRankings(%d, %q): %v", currentStatsYear, key, err)
			}
			if len(rankings) == 0 {
				t.Fatalf("no teams ranked by %q in %d", key, currentStatsYear)
			}
			if len(rankings) > teamRankingLimit {
				t.Errorf("got %d rows, limit is %d", len(rankings), teamRankingLimit)
			}

			def, ok := teamStatDefByKey(key)
			if !ok {
				t.Fatalf("TeamStatKeys returned %q but teamStatDefByKey does not know it", key)
			}

			for i, r := range rankings {
				if r.TeamID == 0 || r.TeamAbbr == "" || r.TeamName == "" {
					t.Errorf("row %d is missing team identity: %+v", i, r)
				}
				if r.GamesPlayed <= 0 {
					t.Errorf("row %d (%s) reports %d games", i, r.TeamAbbr, r.GamesPlayed)
				}
				if i == 0 {
					continue
				}
				prev := rankings[i-1].Value
				if def.descending && r.Value > prev {
					t.Errorf("row %d (%.2f) outranks row %d (%.2f) in a descending stat", i, r.Value, i-1, prev)
				}
				if !def.descending && r.Value < prev {
					t.Errorf("row %d (%.2f) outranks row %d (%.2f) in an ascending stat", i, r.Value, i-1, prev)
				}
			}
		})
	}
}

func TestGetTeamStatRankings_UnknownStat(t *testing.T) {
	repo := teamStatsRepo(t)

	_, err := repo.GetTeamStatRankings(currentStatsYear, "nonsense")
	if !errors.Is(err, models.ErrUnknownTeamStat) {
		t.Fatalf("got %v, want ErrUnknownTeamStat", err)
	}
}

func TestGetTeamStatLeadersByYear_CoversEveryCategory(t *testing.T) {
	repo := teamStatsRepo(t)

	leaders, err := repo.GetTeamStatLeadersByYear(currentStatsYear)
	if err != nil {
		t.Fatalf("GetTeamStatLeadersByYear: %v", err)
	}

	byDescription := map[string][]models.TeamStatLeader{}
	for _, l := range leaders {
		byDescription[l.Description] = append(byDescription[l.Description], l)
	}

	for _, def := range teamStatDefs {
		got := byDescription[def.description]
		if len(got) != teamLeadersPerCategory {
			t.Errorf("%q: got %d leaders, want %d", def.description, len(got), teamLeadersPerCategory)
			continue
		}
		for i, l := range got {
			if l.Rank != i+1 {
				t.Errorf("%q: row %d has rank %d", def.description, i, l.Rank)
			}
			if l.TeamID == 0 || l.TeamAbbr == "" || l.Value == "" {
				t.Errorf("%q: incomplete row %+v", def.description, l)
			}
		}

		rankings, err := repo.GetTeamStatRankings(currentStatsYear, def.key)
		if err != nil {
			t.Fatalf("GetTeamStatRankings(%q): %v", def.key, err)
		}
		if len(rankings) > 0 && rankings[0].TeamID != got[0].TeamID {
			t.Errorf("%q: leaders say %s is first, rankings say %s",
				def.description, got[0].TeamAbbr, rankings[0].TeamAbbr)
		}
	}
}

func TestGetTeamStatRankings_PointsAgreeWithSource(t *testing.T) {
	repo := teamStatsRepo(t)
	db := repo.DB()
	seasonID := currentStatsYear * 10

	ppg, err := repo.GetTeamStatRankings(currentStatsYear, "ppg")
	if err != nil {
		t.Fatalf("ppg: %v", err)
	}
	oppg, err := repo.GetTeamStatRankings(currentStatsYear, "oppg")
	if err != nil {
		t.Fatalf("oppg: %v", err)
	}

	allowed := map[int64]float64{}
	for _, r := range oppg {
		allowed[r.TeamID] = r.Value
	}

	const teamGamesCTE = `
		WITH team_games AS (
		    SELECT g.game_id, g.home_team_id AS team_id, g.away_score AS pts_against
		    FROM games g WHERE g.season_id = $1 AND g.status = 'Final'
		    UNION ALL
		    SELECT g.game_id, g.away_team_id, g.home_score
		    FROM games g WHERE g.season_id = $1 AND g.status = 'Final'
		)`

	for _, r := range ppg {
		var wantPts float64
		var games int
		err := db.QueryRow(teamGamesCTE+`
			SELECT
			    COUNT(DISTINCT tg.game_id),
			    ROUND(SUM(pgl.pts)::numeric / NULLIF(COUNT(DISTINCT tg.game_id), 0), 1)::float
			FROM team_games tg
			JOIN player_game_logs pgl
			  ON pgl.game_id = tg.game_id AND pgl.team_id = tg.team_id
			WHERE tg.team_id = $2`, seasonID, r.TeamID).Scan(&games, &wantPts)
		if err != nil {
			t.Fatalf("points source query for team %d: %v", r.TeamID, err)
		}

		if r.GamesPlayed != games {
			t.Errorf("%s: endpoint says %d games, logs say %d", r.TeamAbbr, r.GamesPlayed, games)
		}
		if math.Abs(r.Value-wantPts) > 0.051 {
			t.Errorf("%s ppg: endpoint %.1f, logs %.1f", r.TeamAbbr, r.Value, wantPts)
		}

		got, ok := allowed[r.TeamID]
		if !ok {
			t.Errorf("%s is ranked by points scored but not by points allowed", r.TeamAbbr)
			continue
		}
		var wantOpp float64
		var oppGames int
		err = db.QueryRow(teamGamesCTE+`
			SELECT COUNT(*), ROUND(AVG(tg.pts_against)::numeric, 1)::float
			FROM team_games tg
			WHERE tg.team_id = $2`, seasonID, r.TeamID).Scan(&oppGames, &wantOpp)
		if err != nil {
			t.Fatalf("points-allowed source query for team %d: %v", r.TeamID, err)
		}
		if math.Abs(got-wantOpp) > 0.051 {
			t.Errorf("%s oppg: endpoint %.1f, official scores %.1f", r.TeamAbbr, got, wantOpp)
		}
	}
}

func TestGetTeamStatRankings_SixManRatingInScale(t *testing.T) {
	repo := teamStatsRepo(t)

	rankings, err := repo.GetTeamStatRankings(currentStatsYear, "6man")
	if err != nil {
		t.Fatalf("6man: %v", err)
	}
	if len(rankings) == 0 {
		t.Fatal("no team has a 6man rating for the season in progress")
	}
	for _, r := range rankings {
		if r.Value < 0 || r.Value > 10 {
			t.Errorf("%s: 6man rating %.2f is outside 0-10", r.TeamAbbr, r.Value)
		}
	}
}

func TestGetTeamStatRankings_AdvancedGamesMatchSource(t *testing.T) {
	repo := teamStatsRepo(t)
	db := repo.DB()
	seasonID := currentStatsYear * 10

	rankings, err := repo.GetTeamStatRankings(currentStatsYear, "ortg")
	if err != nil {
		t.Fatalf("ortg: %v", err)
	}
	if len(rankings) == 0 {
		t.Fatal("no team has an offensive rating for the season in progress")
	}

	for _, r := range rankings {
		var advGames, finalGames int
		err := db.QueryRow(`
			WITH team_games AS (
			    SELECT g.game_id, g.home_team_id AS team_id
			    FROM games g WHERE g.season_id = $1 AND g.status = 'Final'
			    UNION ALL
			    SELECT g.game_id, g.away_team_id
			    FROM games g WHERE g.season_id = $1 AND g.status = 'Final'
			)
			SELECT
			    COUNT(a.game_id),
			    COUNT(*)
			FROM team_games tg
			LEFT JOIN team_stats_advanced a
			  ON a.game_id = tg.game_id AND a.team_id = tg.team_id
			WHERE tg.team_id = $2`, seasonID, r.TeamID).Scan(&advGames, &finalGames)
		if err != nil {
			t.Fatalf("source query for team %d: %v", r.TeamID, err)
		}
		if r.GamesPlayed != advGames {
			t.Errorf("%s: endpoint reports %d rated games, team_stats_advanced has %d (of %d played)",
				r.TeamAbbr, r.GamesPlayed, advGames, finalGames)
		}
	}
}

func TestGetTeamStatRankings_SeasonWithNoFinalGames(t *testing.T) {
	repo := teamStatsRepo(t)

	rankings, err := repo.GetTeamStatRankings(2090, "ppg")
	if err != nil {
		t.Fatalf("GetTeamStatRankings: %v", err)
	}
	if len(rankings) != 0 {
		t.Errorf("got %d rows for an unplayed season, want none", len(rankings))
	}

	leaders, err := repo.GetTeamStatLeadersByYear(2090)
	if err != nil {
		t.Fatalf("GetTeamStatLeadersByYear: %v", err)
	}
	if len(leaders) != 0 {
		t.Errorf("got %d leaders for an unplayed season, want none", len(leaders))
	}
}

func TestGetAllSeasonStats_SixManRating(t *testing.T) {
	db := requireDB(t)
	players := NewPlayerRepository(nil, db)
	seasonID := currentStatsYear * 10

	var playerID int64
	err := db.QueryRow(`
		SELECT pgl.player_id
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN player_game_ratings pr
		  ON pr.game_id = pgl.game_id AND pr.player_id = pgl.player_id
		JOIN season_averages sa
		  ON sa.player_id = pgl.player_id AND sa.season_id = g.season_id
		WHERE g.season_id = $1 AND g.status = 'Final'
		GROUP BY pgl.player_id
		HAVING COUNT(DISTINCT pgl.game_id) >= 10
		ORDER BY pgl.player_id
		LIMIT 1`, seasonID).Scan(&playerID)
	if err != nil {
		t.Skipf("no rated player with season averages in %d: %v", currentStatsYear, err)
	}

	stats, err := players.GetAllSeasonStats(playerID, seasonID)
	if err != nil {
		t.Fatalf("GetAllSeasonStats: %v", err)
	}
	if stats == nil {
		t.Fatalf("player %d has season_averages rows but no stats came back", playerID)
	}
	if stats.AvgSixManRating == nil {
		t.Fatalf("player %d has rated games but avg_six_man_rating is null", playerID)
	}
	if *stats.AvgSixManRating < 0 || *stats.AvgSixManRating > 10 {
		t.Errorf("avg 6man rating %.2f is outside 0-10", *stats.AvgSixManRating)
	}
	if stats.SixManGames <= 0 {
		t.Errorf("rating is present but it covers %d games", stats.SixManGames)
	}

	var want float64
	var wantGames int
	err = db.QueryRow(`
		SELECT ROUND(AVG(r.rating), 2)::float, COUNT(*)::integer
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN LATERAL (
			SELECT pr.rating
			FROM player_game_ratings pr
			WHERE pr.game_id = pgl.game_id AND pr.player_id = pgl.player_id
			ORDER BY pr.formula_version DESC
			LIMIT 1
		) r ON true
		WHERE pgl.player_id = $1 AND g.season_id = $2 AND g.status = 'Final'`,
		playerID, seasonID).Scan(&want, &wantGames)
	if err != nil {
		t.Fatalf("source query: %v", err)
	}
	if math.Abs(*stats.AvgSixManRating-want) > 0.011 {
		t.Errorf("avg 6man rating: endpoint %.2f, ratings table %.2f", *stats.AvgSixManRating, want)
	}
	if stats.SixManGames != wantGames {
		t.Errorf("rated games: endpoint %d, ratings table %d", stats.SixManGames, wantGames)
	}
}

func TestGetAllSeasonStats_SixManRatingAbsentBeforeRatings(t *testing.T) {
	db := requireDB(t)
	players := NewPlayerRepository(nil, db)

	var playerID int64
	var seasonID int
	err := db.QueryRow(`
		SELECT sa.player_id, sa.season_id
		FROM season_averages sa
		WHERE sa.gp > 0
		  AND sa.season_id < (SELECT MIN(season_year) * 10 FROM player_game_ratings)
		ORDER BY sa.season_id DESC, sa.player_id
		LIMIT 1`).Scan(&playerID, &seasonID)
	if err != nil {
		t.Skipf("no season_averages row older than the ratings: %v", err)
	}

	stats, err := players.GetAllSeasonStats(playerID, seasonID)
	if err != nil {
		t.Fatalf("GetAllSeasonStats: %v", err)
	}
	if stats == nil {
		t.Skipf("player %d has no stats for season %d", playerID, seasonID)
	}
	if stats.AvgSixManRating != nil {
		t.Errorf("season %d predates the ratings but served %.2f", seasonID, *stats.AvgSixManRating)
	}
	if stats.SixManGames != 0 {
		t.Errorf("season %d predates the ratings but claims %d rated games", seasonID, stats.SixManGames)
	}
}
