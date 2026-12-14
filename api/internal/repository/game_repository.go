package repository

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"strconv"
	"time"

	"github.com/ryanmogauro/6man/api/internal/models"
	"github.com/supabase-community/postgrest-go"
	sp "github.com/supabase-community/supabase-go"
)

type GameRepository struct {
	client *sp.Client
	db     *sql.DB
}

func NewGameRepository(client *sp.Client, db *sql.DB) *GameRepository {
	return &GameRepository{client: client, db: db}
}

// firstTipOffSeason is the first season_id whose rows carry a real tip-off
// instant in game_date throughout, rather than a mix of those and bare days.
const firstTipOffSeason = 20260

// logicalGameDateExpr maps a games row to the date its slate belongs to.
//
// From firstTipOffSeason on, this is the Eastern date of game_date. Earlier
// seasons mix real tip-off times, where the slate flips at 3am Pacific, with
// date-only rows stored as midnight UTC, where the UTC date is the game date.
var logicalGameDateExpr = `
		CASE
			WHEN g.season_id >= ` + strconv.Itoa(firstTipOffSeason) + `
			THEN (g.game_date AT TIME ZONE 'America/New_York')::date
			WHEN (g.game_date AT TIME ZONE 'UTC')::time = '00:00:00'
			THEN (g.game_date AT TIME ZONE 'UTC')::date
			ELSE ((g.game_date AT TIME ZONE 'America/Los_Angeles') - interval '3 hours')::date
		END`

// All games belonging to one logical NBA game date, with team information.
func (r *GameRepository) ListByDateWithTeams(ctx context.Context, date time.Time) ([]models.GameWithTeams, error) {
	day := date.Format("2006-01-02")

	query := `
		SELECT 
			g.game_id,
			g.season_id,
			g.season_type,
			g.game_date,
			g.home_team_id,
			g.away_team_id,
			g.home_score,
			g.away_score,
			g.arena_id,
			g.period,
			g.clock,
			g.status,
			g.national_broadcaster,
			g.updated_at,
			ht.abbreviation as home_team_abbreviation,
			ht.nickname as home_team_nickname,
			at.abbreviation as away_team_abbreviation,
			at.nickname as away_team_nickname,
			COALESCE(CONCAT(hs.wins, '-', hs.losses), '') as home_team_record,
			COALESCE(CONCAT(as_.wins, '-', as_.losses), '') as away_team_record,
			g.description,
			g.series_score_text
		FROM games g
		LEFT JOIN teams ht ON g.home_team_id = ht.team_id
		LEFT JOIN teams at ON g.away_team_id = at.team_id
		LEFT JOIN standings hs ON g.home_team_id = hs.team_id AND hs.season_id = ` + strconv.Itoa(currentSeason) + `
		LEFT JOIN standings as_ ON g.away_team_id = as_.team_id AND as_.season_id = ` + strconv.Itoa(currentSeason) + `
		-- The range is a cheap pre-filter so the exact test below runs on a
		-- handful of rows. It is deliberately wider than needed (games.game_date
		-- has no index today, and the window must hold regardless of how the
		-- session interprets the bare date); the CASE does the real filtering.
		WHERE g.game_date >= ($1::date - interval '2 days')
		  AND g.game_date <  ($1::date + interval '2 days')
		  AND` + logicalGameDateExpr + ` = $1::date
		ORDER BY g.game_date ASC
	`

	rows, err := r.db.QueryContext(ctx, query, day)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var games []models.GameWithTeams
	for rows.Next() {
		var game models.GameWithTeams
		err := rows.Scan(
			&game.GameID,
			&game.SeasonID,
			&game.SeasonType,
			&game.GameDate,
			&game.HomeTeamID,
			&game.AwayTeamID,
			&game.HomeScore,
			&game.AwayScore,
			&game.ArenaID,
			&game.Period,
			&game.Clock,
			&game.Status,
			&game.Network,
			&game.UpdatedAt,
			&game.HomeTeamAbbreviation,
			&game.HomeTeamNickname,
			&game.AwayTeamAbbreviation,
			&game.AwayTeamNickname,
			&game.HomeTeamRecord,
			&game.AwayTeamRecord,
			&game.Description,
			&game.SeriesScoreText,
		)
		if err != nil {
			return nil, err
		}
		games = append(games, game)
	}

	if err = rows.Err(); err != nil {
		return nil, err
	}

	return games, nil
}

func (r *GameRepository) GetByID(ctx context.Context, gameID int64) (*models.Game, error) {
	var game models.Game

	qb := r.client.From("games").Select("*", "1", false)
	qb.Eq("game_id", strconv.FormatInt(gameID, 10))

	data, _, err := qb.Single().Execute()
	if err != nil {
		return nil, err
	}

	err = json.Unmarshal(data, &game)
	if err != nil {
		return nil, err
	}
	return &game, nil
}

// PlayerGameLogsByGameID returns one team's box score for a game, including
// each player's 6man rating.
//
// This runs as SQL rather than through PostgREST, which is slower here and
// cannot embed player_game_ratings (no foreign key).
func (r *GameRepository) PlayerGameLogsByGameID(ctx context.Context, gameID int64, teamID int64) ([]models.PlayerGameLogWithName, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	// The lateral keeps the newest formula version, so a future version cannot
	// duplicate a player's row. LEFT so unrated games still return their box score.
	const query = `
		SELECT
			pgl.game_id, pgl.player_id, pgl.team_id,
			pgl.min, pgl.fgm, pgl.fga, pgl.fg_pct,
			pgl.fg3m, pgl.fg3a, pgl.fg3_pct,
			pgl.ftm, pgl.fta, pgl.ft_pct,
			pgl.oreb, pgl.dreb, pgl.reb, pgl.ast,
			pgl.stl, pgl.blk, pgl.tov, pgl.pf, pgl.pts,
			pgl.plus_minus, pgl.wl, pgl.starter,
			p.full_name,
			rating.rating,
			(gs.player_id IS NOT NULL) AS is_starter,
			gs.start_position
		FROM player_game_logs pgl
		LEFT JOIN players p ON p.player_id = pgl.player_id
		LEFT JOIN LATERAL (
			SELECT r.rating
			FROM player_game_ratings r
			WHERE r.game_id = pgl.game_id AND r.player_id = pgl.player_id
			ORDER BY r.formula_version DESC
			LIMIT 1
		) rating ON true
		-- Starters come from game_starters, not pgl.starter, which is null for
		-- most rows. A player started iff a row exists here; start_position is
		-- informational and is null for some of them.
		-- Matching game_id/team_id against the parameters rather than against
		-- pgl keeps the numeric column comparable to a literal, so the
		-- idx_game_starters_game_id index is used.
		LEFT JOIN game_starters gs
			ON gs.game_id = $1 AND gs.team_id = $2 AND gs.player_id = pgl.player_id
		WHERE pgl.game_id = $1 AND pgl.team_id = $2`

	rows, err := r.db.QueryContext(ctx, query, gameID, teamID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute player game logs query: %w", err)
	}
	defer rows.Close()

	logs := []models.PlayerGameLogWithName{}
	for rows.Next() {
		var l models.PlayerGameLogWithName
		var fullName *string
		if err := rows.Scan(
			&l.GameID, &l.PlayerID, &l.TeamID,
			&l.Min, &l.FGM, &l.FGA, &l.FGPct,
			&l.FG3M, &l.FG3A, &l.FG3Pct,
			&l.FTM, &l.FTA, &l.FTPct,
			&l.OReb, &l.DReb, &l.Reb, &l.Ast,
			&l.Stl, &l.Blk, &l.Tov, &l.PF, &l.Pts,
			&l.PlusMinus, &l.WL, &l.Starter,
			&fullName,
			&l.SixManRating,
			&l.IsStarter,
			&l.StartPosition,
		); err != nil {
			return nil, fmt.Errorf("failed to scan player game log: %w", err)
		}
		if fullName != nil {
			l.PlayerName = *fullName
		}
		logs = append(logs, l)
	}

	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return logs, nil
}

func (r *GameRepository) PlayerGameLogsBySeason(ctx context.Context, season int, playerID int64) ([]models.PlayerGameLog, error) {
	var playerGameLogs []models.PlayerGameLog

	selectQuery := "*, games!inner(season_id)"
	qb := r.client.From("player_game_logs").Select(selectQuery, "", false)

	qb = qb.Eq("games.season_id", strconv.Itoa(season))
	qb = qb.Eq("player_id", strconv.FormatInt(playerID, 10))

	data, _, err := qb.Execute()
	if err != nil {
		return nil, err
	}

	err = json.Unmarshal(data, &playerGameLogs)
	if err != nil {
		return nil, err
	}
	return playerGameLogs, nil
}

func (r *GameRepository) TopPerformancesByDate(
	ctx context.Context, date time.Time,
) ([]models.PlayerGameLogWithName, error) {
	var rawLogs []struct {
		models.PlayerGameLog
		Players struct {
			FullName *string `json:"full_name"`
		} `json:"players"`
	}

	md := date.Format("01-02") // "03-21"

	selectQuery := "*, players(full_name), games!inner(game_date)"

	qb := r.client.
		From("player_game_logs").
		Select(selectQuery, "", false).
		Eq("games.md", md).
		Order("pts", &postgrest.OrderOpts{
			Ascending:  false,
			NullsFirst: false,
		}).
		Limit(5, "")

	data, _, err := qb.Execute()
	if err != nil {
		return nil, err
	}
	if err := json.Unmarshal(data, &rawLogs); err != nil {
		return nil, err
	}

	logs := make([]models.PlayerGameLogWithName, len(rawLogs))
	for i, rawLog := range rawLogs {
		logs[i] = models.PlayerGameLogWithName{
			PlayerGameLog: rawLog.PlayerGameLog,
		}
		if rawLog.Players.FullName != nil {
			logs[i].PlayerName = *rawLog.Players.FullName
		}
	}
	return logs, nil
}

func (r *GameRepository) GetScoreboxByGameID(ctx context.Context, gameID int64) (*models.Scorebox, error) {
	var scorebox models.Scorebox
	// Select only the fields we want (Q1-Q4 + OT1-OT4)
	selectQuery := "game_id, home_team_id, away_team_id, h_q1, h_q2, h_q3, h_q4, h_ot1, h_ot2, h_ot3, h_ot4, h_total, a_q1, a_q2, a_q3, a_q4, a_ot1, a_ot2, a_ot3, a_ot4, a_total"
	qb := r.client.From("game_line_scores").Select(selectQuery, "1", false)
	qb.Eq("game_id", strconv.FormatInt(gameID, 10))

	data, _, err := qb.Single().Execute()
	if err != nil {
		// Check if no record found
		if err.Error() == "Postgrest response error: PGRST200: No rows found" {
			return nil, nil // Return nil, nil if not found
		}
		return nil, err
	}

	err = json.Unmarshal(data, &scorebox)
	if err != nil {
		return nil, err
	}
	return &scorebox, nil
}

func (r *GameRepository) GetPregameOddsByID(ctx context.Context, gameID int64) (*models.PregameOdds, error) {
	var odds models.PregameOdds

	selectQuery := "spread, total, moneyline_away, moneyline_home"
	qb := r.client.From("pregame_odds").Select(selectQuery, "1", false)
	qb.Eq("game_id", strconv.FormatInt(gameID, 10))

	data, _, err := qb.Single().Execute()
	if err != nil {
		if err.Error() == "Postgrest response error: PGRST200: No rows found" {
			return nil, nil // Return nil, nil if not found
		}
		return nil, err
	}

	err = json.Unmarshal(data, &odds)
	if err != nil {
		return nil, err
	}
	return &odds, nil
}

func (r *GameRepository) GetLiveOddsByGameID(ctx context.Context, gameID int64) (*models.LiveOdds, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT spread, total, moneyline_away, moneyline_home, updated_at
		FROM live_odds
		WHERE game_id = $1
		LIMIT 1
	`

	var spread sql.NullFloat64
	var total sql.NullFloat64
	var moneylineAway sql.NullInt64
	var moneylineHome sql.NullInt64
	var updatedAt sql.NullTime

	row := r.db.QueryRowContext(ctx, query, gameID)
	if err := row.Scan(&spread, &total, &moneylineAway, &moneylineHome, &updatedAt); err != nil {
		if err == sql.ErrNoRows {
			return nil, nil
		}
		return nil, fmt.Errorf("failed to query live odds: %w", err)
	}

	var lo models.LiveOdds
	if spread.Valid {
		lo.Spread = &spread.Float64
	}
	if total.Valid {
		lo.Total = &total.Float64
	}
	if moneylineAway.Valid {
		v := int(moneylineAway.Int64)
		lo.MoneylineAway = &v
	}
	if moneylineHome.Valid {
		v := int(moneylineHome.Int64)
		lo.MoneylineHome = &v
	}
	if updatedAt.Valid {
		lo.UpdatedAt = &updatedAt.Time
	}

	return &lo, nil
}

func (r *GameRepository) GetGameMetadata(ctx context.Context, gameID int64) (*models.GameMetadata, error) {
	query := `
		SELECT 
			CAST(gm.attendance AS INTEGER) as attendance,
			gm.national_network,
			gm.date_string,
			gm.referees,
			gm.highlight_link,
			a.arena_name as arena_name,
			a.city as arena_city,
			a.state as arena_state,
			a.capacity as arena_capacity,
			a.year_opened,
			a.year_closed,
			a.address
		FROM game_metadata gm
		LEFT JOIN arenas a ON gm.arena_id = a.arena_id
		WHERE gm.game_id = $1
	`

	var metadata models.GameMetadata
	row := r.db.QueryRowContext(ctx, query, gameID)

	err := row.Scan(
		&metadata.Attendance,
		&metadata.NationalNetwork,
		&metadata.DateString,
		&metadata.Referees,
		&metadata.HighlightLink,
		&metadata.ArenaName,
		&metadata.ArenaCity,
		&metadata.ArenaState,
		&metadata.ArenaCapacity,
		&metadata.YearOpened,
		&metadata.YearClosed,
		&metadata.Address,
	)
	if err != nil {
		if err == sql.ErrNoRows {
			return &models.GameMetadata{}, nil
		}
		return nil, err
	}

	return &metadata, nil
}

// AddGameHighlight updates the highlight_link for a specific game in game_metadata table
func (r *GameRepository) AddGameHighlight(ctx context.Context, gameID int64, highlightLink string) error {
	if r.db == nil {
		return fmt.Errorf("database connection not initialized")
	}

	query := `
		UPDATE game_metadata 
		SET highlight_link = $1 
		WHERE game_id = $2`

	_, err := r.db.ExecContext(ctx, query, highlightLink, gameID)
	if err != nil {
		return fmt.Errorf("failed to update game highlight: %w", err)
	}

	return nil
}

// GetGameTeamStandings retrieves team standings for both home and away teams
func (r *GameRepository) GetGameTeamStandings(ctx context.Context, homeTeamID, awayTeamID int64) (*models.GameTeamStandings, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT 
			team_id,
			conference, 
			playoff_rank, 
			wins, 
			losses, 
			last_ten, 
			conference_games_back 
		FROM standings 
		WHERE season_id = ` + strconv.Itoa(currentSeason) + ` AND (team_id = $1 OR team_id = $2)
		ORDER BY team_id`

	rows, err := r.db.QueryContext(ctx, query, homeTeamID, awayTeamID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute standings query: %w", err)
	}
	defer rows.Close()

	standings := &models.GameTeamStandings{}

	for rows.Next() {
		var teamID int64
		var standingInfo models.TeamStandingsInfo

		err := rows.Scan(
			&teamID,
			&standingInfo.Conference,
			&standingInfo.PlayoffRank,
			&standingInfo.Wins,
			&standingInfo.Losses,
			&standingInfo.LastTen,
			&standingInfo.ConferenceGamesBack,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan standings: %w", err)
		}

		if teamID == homeTeamID {
			standings.HomeTeamStandings = &standingInfo
		} else if teamID == awayTeamID {
			standings.AwayTeamStandings = &standingInfo
		}
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return standings, nil
}

func (r *GameRepository) GetExpectedStarters(ctx context.Context, gameID int64) ([]models.ExpectedStarter, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT es.player_id, es.position, p.last_name, p.jersey, r.team_id
		FROM expected_starters es
		LEFT JOIN players p ON p.player_id = es.player_id 
		LEFT JOIN team_rosters r ON p.player_id = r.player_id
		WHERE es.game_id = $1 AND r.season_id = ` + strconv.Itoa(currentSeason) + `
	`

	rows, err := r.db.QueryContext(ctx, query, gameID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute query: %w", err)
	}
	defer rows.Close()

	var starters []models.ExpectedStarter
	for rows.Next() {
		var starter models.ExpectedStarter
		err := rows.Scan(
			&starter.PlayerID,
			&starter.Position,
			&starter.LastName,
			&starter.Jersey,
			&starter.TeamID,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}
		starters = append(starters, starter)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return starters, nil
}

func (r *GameRepository) GetPlayoffSeriesBySeason(ctx context.Context, seasonID int) ([]models.PlayoffSeries, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT
			psg.series_id,
			htps.playoff_rank AS home_seed,
			atps.playoff_rank AS away_seed,
			at.abbreviation AS away_abbr,
			ht.abbreviation AS home_abbr,
			at.nickname AS away_name,
			ht.nickname AS home_name,
			at.conference AS away_conf,
			ht.conference AS home_conf,
			g.home_team_id AS home_team_id,
			g.away_team_id AS away_team_id,
			g.home_score AS home_team_score,
			g.away_score AS away_team_score,
			g.game_id AS game_id,
			g.game_date AS game_date,
			g.period AS period,
			g.clock AS clock,
			g.status AS status,
			psg.game_num,
			psg.description AS series_description
		FROM games g
		JOIN playoff_series_games psg ON psg.game_id = g.game_id
		JOIN playoff_seeds htps
			ON htps.team_id = g.home_team_id
			AND htps.season_id = g.season_id
		JOIN playoff_seeds atps
			ON atps.team_id = g.away_team_id
			AND atps.season_id = g.season_id
		JOIN teams at ON at.team_id = g.away_team_id
		JOIN teams ht ON ht.team_id = g.home_team_id
		WHERE g.season_id = $1
		ORDER BY psg.series_id, psg.game_num
	`

	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute playoff series query: %w", err)
	}
	defer rows.Close()

	type seriesAccumulator struct {
		series   *models.PlayoffSeries
		highTeam int64
		lowTeam  int64
	}

	seriesByID := make(map[int64]*seriesAccumulator)
	orderedSeriesIDs := make([]int64, 0)

	for rows.Next() {
		var (
			seriesID          int64
			homeSeed          int
			awaySeed          int
			awayAbbr          string
			homeAbbr          string
			awayName          string
			homeName          string
			awayConf          string
			homeConf          string
			homeTeamID        int64
			awayTeamID        int64
			homeTeamScore     sql.NullInt64
			awayTeamScore     sql.NullInt64
			gameID            int64
			gameDate          time.Time
			period            sql.NullInt16
			clock             sql.NullString
			status            string
			gameNum           int
			seriesDescription string
		)

		err := rows.Scan(
			&seriesID,
			&homeSeed,
			&awaySeed,
			&awayAbbr,
			&homeAbbr,
			&awayName,
			&homeName,
			&awayConf,
			&homeConf,
			&homeTeamID,
			&awayTeamID,
			&homeTeamScore,
			&awayTeamScore,
			&gameID,
			&gameDate,
			&period,
			&clock,
			&status,
			&gameNum,
			&seriesDescription,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan playoff series row: %w", err)
		}

		acc, ok := seriesByID[seriesID]
		if !ok {
			series := &models.PlayoffSeries{
				SeriesID:   seriesID,
				SeriesDesc: seriesDescription,
				Games:      make([]models.PlayoffGame, 0),
			}

			if homeSeed <= awaySeed {
				series.HighSeedNbr = homeSeed
				series.HighSeedAbbr = homeAbbr
				series.HighSeedName = homeName
				series.HighSeedConf = homeConf
				series.LowSeedNbr = awaySeed
				series.LowSeedAbbr = awayAbbr
				series.LowSeedName = awayName
				series.LowSeedConf = awayConf
				acc = &seriesAccumulator{series: series, highTeam: homeTeamID, lowTeam: awayTeamID}
			} else {
				series.HighSeedNbr = awaySeed
				series.HighSeedAbbr = awayAbbr
				series.HighSeedName = awayName
				series.HighSeedConf = awayConf
				series.LowSeedNbr = homeSeed
				series.LowSeedAbbr = homeAbbr
				series.LowSeedName = homeName
				series.LowSeedConf = homeConf
				acc = &seriesAccumulator{series: series, highTeam: awayTeamID, lowTeam: homeTeamID}
			}

			seriesByID[seriesID] = acc
			orderedSeriesIDs = append(orderedSeriesIDs, seriesID)
		}

		var gamePeriod *int
		if period.Valid {
			p := int(period.Int16)
			gamePeriod = &p
		}

		var gameClock *string
		if clock.Valid {
			c := clock.String
			gameClock = &c
		}

		homeScore := 0
		if homeTeamScore.Valid {
			homeScore = int(homeTeamScore.Int64)
		}

		awayScore := 0
		if awayTeamScore.Valid {
			awayScore = int(awayTeamScore.Int64)
		}

		acc.series.Games = append(acc.series.Games, models.PlayoffGame{
			GameID:        gameID,
			GameDate:      gameDate,
			GameNum:       gameNum,
			GameStatus:    status,
			Period:        gamePeriod,
			Clock:         gameClock,
			HomeTeamID:    homeTeamID,
			HomeTeamScore: homeScore,
			HomeTeamName:  homeName,
			AwayTeamID:    awayTeamID,
			AwayTeamScore: awayScore,
			AwayTeamName:  awayName,
		})

		if acc.series.GameOneDate.IsZero() || gameDate.Before(acc.series.GameOneDate) {
			acc.series.GameOneDate = gameDate
		}

		if homeTeamScore.Valid && awayTeamScore.Valid && homeScore != awayScore {
			var winnerTeamID int64
			if homeScore > awayScore {
				winnerTeamID = homeTeamID
			} else {
				winnerTeamID = awayTeamID
			}

			if winnerTeamID == acc.highTeam {
				acc.series.HighSeedSeriesWins++
			} else if winnerTeamID == acc.lowTeam {
				acc.series.LowSeedSeriesWins++
			}
		}
	}

	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("playoff series rows iteration error: %w", err)
	}

	results := make([]models.PlayoffSeries, 0, len(orderedSeriesIDs))
	for _, seriesID := range orderedSeriesIDs {
		results = append(results, *seriesByID[seriesID].series)
	}

	return results, nil
}

// GetGameTeamStats returns both teams' stats for one game, leaving each half
// nil when nothing is recorded. Traditional stats are summed from
// player_game_logs, so they cover games in progress.
func (r *GameRepository) GetGameTeamStats(ctx context.Context, gameID int64) (*models.GameTeamStats, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	stats := &models.GameTeamStats{GameID: gameID}

	err := r.db.QueryRowContext(ctx,
		`SELECT home_team_id::bigint, away_team_id::bigint, home_score, away_score
		 FROM games WHERE game_id = $1`,
		gameID,
	).Scan(&stats.HomeTeamID, &stats.AwayTeamID, &stats.HomeScore, &stats.AwayScore)
	if err == sql.ErrNoRows {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("failed to read game %d: %w", gameID, err)
	}

	if err := r.loadTeamBoxStats(ctx, stats); err != nil {
		return nil, err
	}
	if err := r.loadTeamAdvancedStats(ctx, stats); err != nil {
		return nil, err
	}

	// Flag totals that don't match the official score, as happens while a game's
	// logs are still being corrected.
	if stats.HasBoxStats() && stats.HomeScore != nil && stats.AwayScore != nil {
		stats.BoxStatsPartial = stats.Home.Points != *stats.HomeScore ||
			stats.Away.Points != *stats.AwayScore
	}

	return stats, nil
}

// loadTeamBoxStats sums the player logs into one row per team.
func (r *GameRepository) loadTeamBoxStats(ctx context.Context, stats *models.GameTeamStats) error {
	const query = `
		SELECT pgl.team_id::bigint,
		       COALESCE(SUM(pgl.pts),  0),
		       COALESCE(SUM(pgl.fgm),  0),
		       COALESCE(SUM(pgl.fga),  0),
		       COALESCE(SUM(pgl.fg3m), 0),
		       COALESCE(SUM(pgl.fg3a), 0),
		       COALESCE(SUM(pgl.ftm),  0),
		       COALESCE(SUM(pgl.fta),  0),
		       COALESCE(SUM(pgl.oreb), 0),
		       COALESCE(SUM(pgl.dreb), 0),
		       COALESCE(SUM(pgl.reb),  0),
		       COALESCE(SUM(pgl.ast),  0),
		       COALESCE(SUM(pgl.stl),  0),
		       COALESCE(SUM(pgl.blk),  0),
		       COALESCE(SUM(pgl.tov),  0),
		       COALESCE(SUM(pgl.pf),   0),
		       COUNT(*)
		FROM player_game_logs pgl
		WHERE pgl.game_id = $1
		GROUP BY pgl.team_id`

	rows, err := r.db.QueryContext(ctx, query, stats.GameID)
	if err != nil {
		return fmt.Errorf("failed to aggregate player logs for game %d: %w", stats.GameID, err)
	}
	defer rows.Close()

	for rows.Next() {
		var side models.TeamBoxStats
		if err := rows.Scan(
			&side.TeamID,
			&side.Points,
			&side.FieldGoalsMade, &side.FieldGoalsAtt,
			&side.ThreesMade, &side.ThreesAtt,
			&side.FreeThrowsMade, &side.FreeThrowsAtt,
			&side.OffensiveReb, &side.DefensiveReb, &side.Rebounds,
			&side.Assists, &side.Steals, &side.Blocks,
			&side.Turnovers, &side.PersonalFouls,
			&side.PlayersRecorded,
		); err != nil {
			return fmt.Errorf("failed to scan team box stats: %w", err)
		}

		switch side.TeamID {
		case stats.HomeTeamID:
			row := side
			stats.Home = &row
		case stats.AwayTeamID:
			row := side
			stats.Away = &row
		}
	}

	return rows.Err()
}

// loadTeamAdvancedStats reads the advanced row for each team, when one exists.
func (r *GameRepository) loadTeamAdvancedStats(ctx context.Context, stats *models.GameTeamStats) error {
	const query = `
		SELECT team_id::bigint,
		       offensive_rating, defensive_rating, net_rating,
		       assist_percentage, assist_to_turnover,
		       offensive_rebound_percentage, defensive_rebound_percentage,
		       rebound_percentage, turnover_ratio,
		       effective_field_goal_percentage, true_shooting_percentage,
		       pace, possessions, pie
		FROM team_stats_advanced
		WHERE game_id = $1`

	rows, err := r.db.QueryContext(ctx, query, stats.GameID)
	if err != nil {
		return fmt.Errorf("failed to read advanced stats for game %d: %w", stats.GameID, err)
	}
	defer rows.Close()

	for rows.Next() {
		var side models.TeamAdvancedStats
		if err := rows.Scan(
			&side.TeamID,
			&side.OffensiveRating, &side.DefensiveRating, &side.NetRating,
			&side.AssistPercentage, &side.AssistToTurnover,
			&side.OffensiveRebPct, &side.DefensiveRebPct,
			&side.ReboundPct, &side.TurnoverRatio,
			&side.EffectiveFGPct, &side.TrueShootingPct,
			&side.Pace, &side.Possessions, &side.PlayerImpactEstimate,
		); err != nil {
			return fmt.Errorf("failed to scan team advanced stats: %w", err)
		}

		switch side.TeamID {
		case stats.HomeTeamID:
			row := side
			stats.HomeAdvanced = &row
		case stats.AwayTeamID:
			row := side
			stats.AwayAdvanced = &row
		}
	}

	return rows.Err()
}
