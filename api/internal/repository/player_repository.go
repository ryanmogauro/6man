package repository

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"log"
	"strconv"
	"strings"

	"github.com/ryanmogauro/6man/api/internal/models"
	sp "github.com/supabase-community/supabase-go"
)

type PlayerRepository struct {
	client *sp.Client
	db     *sql.DB
}

func NewPlayerRepository(client *sp.Client, db *sql.DB) *PlayerRepository {
	return &PlayerRepository{client: client, db: db}
}

func (r *PlayerRepository) List(limit int, search string) ([]models.PlayerSearch, error) {
	qb := r.client.From("players").Select("player_id, full_name", "1", false)
	if search != "" {
		qb = qb.Ilike("full_name", "%"+search+"%")
	}

	if limit > 0 {
		qb = qb.Limit(limit, "")
	}

	var players []models.PlayerSearch
	data, _, err := qb.Execute()

	if err != nil {
		return nil, err
	}
	err = json.Unmarshal(data, &players)
	if err != nil {
		return nil, fmt.Errorf("failed to unmarshal players data: %w", err)
	}
	return players, nil
}

func (r *PlayerRepository) GetByID(id int64) (*models.Player, error) {
	selectQuery := `*, colleges(college_id, name, is_college), countries(country_id, iso2, alpha3)`

	data, _, err := r.client.
		From("players").Select(selectQuery, "", false).
		Eq("player_id", strconv.FormatInt(id, 10)).
		Single().
		Execute()
	if err != nil {
		if err.Error() == "Postgrest response error: PGRST200: No rows found" ||
			strings.Contains(err.Error(), "PGRST116") ||
			strings.Contains(err.Error(), "no rows returned") {
			return nil, nil
		}
		return nil, fmt.Errorf("failed to execute query for player by ID: %w", err)
	}

	player := models.Player{}
	err = json.Unmarshal(data, &player)
	if err != nil {
		return nil, fmt.Errorf("failed to unmarshal player data: %w", err)
	}
	return &player, nil
}

func (r *PlayerRepository) GetAwards(id int64) ([]models.RawPlayerAward, error) {
	qb := r.client.From("player_awards").Select("award_title, season, award_team_number", "1", false)
	qb.Eq("player_id", strconv.FormatInt(id, 10))

	var awards []models.RawPlayerAward
	data, _, err := qb.Execute()

	if err != nil {
		return nil, err
	}

	err = json.Unmarshal(data, &awards)

	if err != nil {
		return nil, fmt.Errorf("failed to unmarshal player award data: %w", err)
	}

	return awards, nil

}

func (r *PlayerRepository) LastFiveGames(id int64) ([]models.PlayerLastFiveGames, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT 
		  g.game_date, 
		  opponent.abbreviation as opponent_abbr,
		  pgl.team_id = g.home_team_id as is_home_team,
		  pgl.min,
		  pgl.pts,
		  pgl.reb,
		  pgl.ast,
		  pgl.plus_minus
		FROM
		  player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN teams opponent ON opponent.team_id = 
		  CASE 
		    WHEN pgl.team_id = g.home_team_id THEN g.away_team_id
		    ELSE g.home_team_id
		  END
		WHERE pgl.player_id = $1
		  -- A null min means the player did not appear (DNP, inactive, or a
		  -- logged-but-unplayed game), so it should not fill a recent-games slot.
		  AND pgl.min IS NOT NULL
		ORDER BY g.game_date DESC
		LIMIT 5`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, id)
	if err != nil {
		return nil, fmt.Errorf("failed to execute query: %w", err)
	}
	defer rows.Close()

	var gameLogs []models.PlayerLastFiveGames
	for rows.Next() {
		var gameLog models.PlayerLastFiveGames
		err := rows.Scan(
			&gameLog.GameDate,
			&gameLog.OpponentAbbr,
			&gameLog.IsHomeTeam,
			&gameLog.Min,
			&gameLog.Pts,
			&gameLog.Reb,
			&gameLog.Ast,
			&gameLog.PlusMinus,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}
		gameLogs = append(gameLogs, gameLog)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return gameLogs, nil
}

func (r *PlayerRepository) GetAllSeasonGames(id int64, seasonId int) ([]models.PlayerSeasonGameLog, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
    SELECT
        p.player_id,
        g.game_id,
        g.game_date,
        g.season_id,
        player_team.abbreviation AS player_team_abbr,
        player_team.nickname AS player_team_nickname,
        CASE
            WHEN p.team_id = g.home_team_id THEN g.home_score
            ELSE g.away_score
        END AS player_team_score,
        opposing_team.abbreviation AS opposing_team_abbr,
        opposing_team.nickname AS opposing_team_nickname,
        CASE
            WHEN p.team_id = g.home_team_id THEN g.away_score
            ELSE g.home_score
        END AS opposing_team_score,
        p.min,
        p.pts,
        p.reb,
        p.ast,
        p.stl,
        p.blk,
        p.tov,
        p.fgm,
        p.fga,
        p.fg_pct,
        p.fg3m,
        p.fg3a,
        p.fg3_pct,
        p.ftm,
        p.fta,
        p.ft_pct,
        p.oreb,
        p.dreb,
        p.pf,
        p.plus_minus,
        rating.rating
    FROM
        player_game_logs p
    JOIN
        games g ON p.game_id = g.game_id
    JOIN
        teams player_team ON p.team_id = player_team.team_id
    JOIN
        teams opposing_team ON opposing_team.team_id = CASE
            WHEN p.team_id = g.home_team_id THEN g.away_team_id
            ELSE g.home_team_id
        END
    -- player_game_ratings is keyed on (game_id, player_id, formula_version), so
    -- a plain join would return one row per formula version and duplicate the
    -- game log. The lateral picks the newest version and yields at most one row.
    -- LEFT because unrated games must still appear.
    LEFT JOIN LATERAL (
        SELECT r.rating
        FROM player_game_ratings r
        WHERE r.game_id = p.game_id AND r.player_id = p.player_id
        ORDER BY r.formula_version DESC
        LIMIT 1
    ) rating ON true
    WHERE
        p.player_id = $1 AND (g.season_id = $2 OR g.season_id = $3)`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, id, seasonId, seasonId+1)
	if err != nil {
		return nil, fmt.Errorf("failed to execute query: %w", err)
	}
	defer rows.Close()

	var logs []models.PlayerSeasonGameLog
	for rows.Next() {
		var gameLog models.PlayerSeasonGameLog
		err := rows.Scan(
			&gameLog.PlayerID,
			&gameLog.GameID,
			&gameLog.GameDate,
			&gameLog.SeasonID,
			&gameLog.PlayerTeamAbbr,
			&gameLog.PlayerTeamNickname,
			&gameLog.PlayerTeamScore,
			&gameLog.OpposingTeamAbbr,
			&gameLog.OpposingTeamNickname,
			&gameLog.OpposingTeamScore,
			&gameLog.Min,
			&gameLog.Pts,
			&gameLog.Reb,
			&gameLog.Ast,
			&gameLog.Stl,
			&gameLog.Blk,
			&gameLog.Tov,
			&gameLog.FGM,
			&gameLog.FGA,
			&gameLog.FGPct,
			&gameLog.FG3M,
			&gameLog.FG3A,
			&gameLog.FG3Pct,
			&gameLog.FTM,
			&gameLog.FTA,
			&gameLog.FTPct,
			&gameLog.OReb,
			&gameLog.DReb,
			&gameLog.PF,
			&gameLog.PlusMinus,
			&gameLog.SixManRating,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}
		logs = append(logs, gameLog)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return logs, nil
}

func (r *PlayerRepository) GetAllSeasonStats(id int64, seasonId int) (*models.PlayerSeasonStats, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		WITH season_rows AS (
			SELECT sa.*
			FROM season_averages sa
			WHERE sa.player_id = $1
				AND sa.season_id = $2
		),
		-- The 6man rating lives per game in player_game_ratings, not in
		-- season_averages, so the season average is computed here rather than
		-- read. The lateral picks the newest formula version per game, the same
		-- way GetAllSeasonGames does, so a rating never counts twice.
		--
		-- A scalar aggregate always yields one row, NULL when the player has no
		-- rated game in the season — ratings only go back to 1996, so older
		-- seasons serve null here rather than a made-up zero. rated_games says
		-- how many games the average actually covers.
		six_man AS (
			SELECT
				AVG(r.rating)::numeric AS avg_rating,
				COUNT(*)::integer      AS rated_games
			FROM player_game_logs pgl
			JOIN games g ON g.game_id = pgl.game_id
			JOIN LATERAL (
				SELECT pr.rating
				FROM player_game_ratings pr
				WHERE pr.game_id = pgl.game_id AND pr.player_id = pgl.player_id
				ORDER BY pr.formula_version DESC
				LIMIT 1
			) r ON true
			WHERE pgl.player_id = $1
				AND g.season_id = $2
				AND g.status = 'Final'
		),
		team_list AS (
			SELECT
				season_id,
				STRING_AGG(DISTINCT team_abbreviation, ', ' ORDER BY team_abbreviation)
					FILTER (WHERE team_id IS NOT NULL AND team_abbreviation IS NOT NULL) AS team_abbr
			FROM season_rows
			GROUP BY season_id
		),
		selected_season AS (
			SELECT *
			FROM season_rows
			WHERE team_id IS NULL
				OR NOT EXISTS (
					SELECT 1
					FROM season_rows total
					WHERE total.team_id IS NULL
				)
		),
		rolled_up AS (
			SELECT
				season_id,
				STRING_AGG(DISTINCT team_abbreviation, ', ' ORDER BY team_abbreviation)
					FILTER (WHERE team_abbreviation IS NOT NULL) AS fallback_team_abbr,
				SUM(gp)::integer AS gp,
				SUM(gs)::integer AS gs,
				SUM(min)::numeric AS min,
				SUM(pts)::numeric AS pts,
				SUM(reb)::numeric AS reb,
				SUM(ast)::numeric AS ast,
				SUM(stl)::numeric AS stl,
				SUM(blk)::numeric AS blk,
				SUM(tov)::numeric AS tov,
				SUM(oreb)::numeric AS oreb,
				SUM(dreb)::numeric AS dreb,
				SUM(pf)::numeric AS pf,
				CASE
					WHEN COUNT(*) = 1 THEN MAX(fg_pct)
					ELSE ROUND((SUM(fg_pct * gp) / NULLIF(SUM(CASE WHEN fg_pct IS NOT NULL THEN gp ELSE 0 END), 0))::numeric, 3)
				END AS fg_pct,
				CASE
					WHEN COUNT(*) = 1 THEN MAX(fg3_pct)
					ELSE ROUND((SUM(fg3_pct * gp) / NULLIF(SUM(CASE WHEN fg3_pct IS NOT NULL THEN gp ELSE 0 END), 0))::numeric, 3)
				END AS fg3_pct,
				CASE
					WHEN COUNT(*) = 1 THEN MAX(ft_pct)
					ELSE ROUND((SUM(ft_pct * gp) / NULLIF(SUM(CASE WHEN ft_pct IS NOT NULL THEN gp ELSE 0 END), 0))::numeric, 3)
				END AS ft_pct
			FROM selected_season
			GROUP BY season_id
		)
		SELECT
			ru.season_id::integer AS season,
			COALESCE(tl.team_abbr, ru.fallback_team_abbr, '') AS team_abbr,
			COALESCE(ru.gp, 0)::integer AS gp,
			ru.gs,
			COALESCE(ROUND(ru.min / NULLIF(ru.gp, 0), 1)::float, 0.0) AS min,
			COALESCE(ROUND(ru.pts / NULLIF(ru.gp, 0), 1)::float, 0.0) AS pts,
			COALESCE(ROUND(ru.reb / NULLIF(ru.gp, 0), 1)::float, 0.0) AS reb,
			COALESCE(ROUND(ru.ast / NULLIF(ru.gp, 0), 1)::float, 0.0) AS ast,
			COALESCE(ROUND(ru.stl / NULLIF(ru.gp, 0), 1)::float, 0.0) AS stl,
			COALESCE(ROUND(ru.blk / NULLIF(ru.gp, 0), 1)::float, 0.0) AS blk,
			COALESCE(ROUND(ru.tov / NULLIF(ru.gp, 0), 1)::float, 0.0) AS turnover,
			ru.fg_pct,
			ru.fg3_pct,
			ru.ft_pct,
			COALESCE(ROUND(ru.oreb / NULLIF(ru.gp, 0), 1)::float, 0.0) AS oreb,
			COALESCE(ROUND(ru.dreb / NULLIF(ru.gp, 0), 1)::float, 0.0) AS dreb,
			COALESCE(ROUND(ru.pf / NULLIF(ru.gp, 0), 1)::float, 0.0) AS pf,
			ROUND(sm.avg_rating, 2)::float AS avg_six_man_rating,
			sm.rated_games AS six_man_games
		FROM rolled_up ru
		LEFT JOIN team_list tl ON tl.season_id = ru.season_id
		CROSS JOIN six_man sm`

	ctx := context.Background()
	row := r.db.QueryRowContext(ctx, query, id, seasonId)

	var season int
	var stat models.PlayerSeasonStats
	err := row.Scan(
		&season,
		&stat.TeamAbbr,
		&stat.GP,
		&stat.GS,
		&stat.Min,
		&stat.Pts,
		&stat.Reb,
		&stat.Ast,
		&stat.Stl,
		&stat.Blk,
		&stat.Turnover,
		&stat.FGPct,
		&stat.FG3Pct,
		&stat.FTPct,
		&stat.OReb,
		&stat.DReb,
		&stat.PF,
		&stat.AvgSixManRating,
		&stat.SixManGames,
	)
	if err != nil {
		if err == sql.ErrNoRows {
			return nil, nil
		}
		log.Printf("[GetAllSeasonStats] Row scan error: %v", err)
		return nil, fmt.Errorf("failed to scan row: %w", err)
	}

	stat.Season = season
	return &stat, nil
}

func (r *PlayerRepository) GetPlayerInjuries(playerID int64) ([]models.PlayerInjury, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT date, notes
		FROM injuries
		WHERE player_id = $1
		ORDER BY date DESC`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, playerID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute query: %w", err)
	}
	defer rows.Close()

	var injuries []models.PlayerInjury
	for rows.Next() {
		var injury models.PlayerInjury
		err := rows.Scan(&injury.Date, &injury.Notes)
		if err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}
		injuries = append(injuries, injury)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return injuries, nil
}

func (r *PlayerRepository) GetPlayerMovements(playerID int64) ([]models.PlayerMovement, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT m.date, m.notes, t.abbreviation
		FROM movement m
		JOIN teams t ON t.team_id = m.team_id
		WHERE m.player_id = $1
		ORDER BY m.date ASC`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, playerID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute query: %w", err)
	}
	defer rows.Close()

	var movements []models.PlayerMovement
	for rows.Next() {
		var movement models.PlayerMovement
		err := rows.Scan(&movement.Date, &movement.Notes, &movement.TeamAbbreviation)
		if err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}
		movements = append(movements, movement)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return movements, nil
}

func (r *PlayerRepository) GetPlayerTrades(playerID int64) ([]models.PlayerTrade, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT tr.trade_id, 
		       tr.trade_date, 
		       t.nickname, 
		       t.abbreviation
		FROM trades tr
		JOIN teams t ON tr.to_team_id = t.team_id
		WHERE tr.player_id = $1
		ORDER BY tr.trade_date ASC`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, playerID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute query: %w", err)
	}
	defer rows.Close()

	var trades []models.PlayerTrade
	for rows.Next() {
		var trade models.PlayerTrade
		err := rows.Scan(&trade.TradeID, &trade.TradeDate, &trade.TeamNickname, &trade.TeamAbbreviation)
		if err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}
		trades = append(trades, trade)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return trades, nil
}

func (r *PlayerRepository) GetPlayerGameLog(playerID int64, gameID int64) (*models.PlayerGameLog, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT
			g.game_id,
			g.player_id,
			g.team_id,
			g.min,
			g.fgm,
			g.fga,
			g.fg_pct,
			g.fg3m,
			g.fg3a,
			g.fg3_pct,
			g.ftm,
			g.fta,
			g.ft_pct,
			g.oreb,
			g.dreb,
			g.reb,
			g.ast,
			g.stl,
			g.blk,
			g.tov,
			g.pf,
			g.pts,
			g.plus_minus,
			g.wl,
			g.starter,
			a.true_shooting_percentage,
			a.usage_percentage,
			a.pie,
			a.net_rating,
			a.offensive_rating,
			a.defensive_rating,
			a.pace
		FROM player_game_logs g
		LEFT JOIN player_advanced_stats a ON g.player_id = a.player_id AND g.game_id = a.game_id
		WHERE g.player_id = $1 AND g.game_id = $2`

	ctx := context.Background()
	row := r.db.QueryRowContext(ctx, query, playerID, gameID)

	var gameLog models.PlayerGameLog
	err := row.Scan(
		&gameLog.GameID,
		&gameLog.PlayerID,
		&gameLog.TeamID,
		&gameLog.Min,
		&gameLog.FGM,
		&gameLog.FGA,
		&gameLog.FGPct,
		&gameLog.FG3M,
		&gameLog.FG3A,
		&gameLog.FG3Pct,
		&gameLog.FTM,
		&gameLog.FTA,
		&gameLog.FTPct,
		&gameLog.OReb,
		&gameLog.DReb,
		&gameLog.Reb,
		&gameLog.Ast,
		&gameLog.Stl,
		&gameLog.Blk,
		&gameLog.Tov,
		&gameLog.PF,
		&gameLog.Pts,
		&gameLog.PlusMinus,
		&gameLog.WL,
		&gameLog.Starter,
		&gameLog.TrueShootingPercentage,
		&gameLog.UsagePercentage,
		&gameLog.PIE,
		&gameLog.NetRating,
		&gameLog.OffensiveRating,
		&gameLog.DefensiveRating,
		&gameLog.Pace,
	)
	if err != nil {
		if err == sql.ErrNoRows {
			return nil, nil
		}
		log.Printf("[GetPlayerGameLog] Row scan error: %v", err)
		return nil, fmt.Errorf("failed to scan row: %w", err)
	}

	return &gameLog, nil
}

func (r *PlayerRepository) GetPlayerSeasonOverview(id int64) (*models.PlayerSeasonOverview, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonsQuery := `
		SELECT DISTINCT season_id
		FROM season_averages
		WHERE player_id = $1
		ORDER BY season_id DESC`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, seasonsQuery, id)
	if err != nil {
		return nil, fmt.Errorf("failed to get seasons: %w", err)
	}
	defer rows.Close()

	var seasons []int
	var mostRecentSeason int
	for rows.Next() {
		var season int
		if err := rows.Scan(&season); err != nil {
			return nil, fmt.Errorf("failed to scan season: %w", err)
		}
		seasons = append(seasons, season)
		if mostRecentSeason == 0 {
			mostRecentSeason = season
		}
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating seasons: %w", err)
	}

	if len(seasons) == 0 {
		return nil, fmt.Errorf("no seasons found for player %d", id)
	}

	gameLogs, err := r.GetAllSeasonGames(id, mostRecentSeason)
	if err != nil {
		return nil, fmt.Errorf("failed to get game logs for season %d: %w", mostRecentSeason, err)
	}

	stats, err := r.GetAllSeasonStats(id, mostRecentSeason)
	if err != nil {
		return nil, fmt.Errorf("failed to get stats for season %d: %w", mostRecentSeason, err)
	}

	return &models.PlayerSeasonOverview{
		MostRecentSeason: mostRecentSeason,
		GameLogs:         gameLogs,
		Stats:            stats,
		AvailableSeasons: seasons,
	}, nil
}

func (r *PlayerRepository) GetPlayerCareerHighs(playerID int64) ([]models.PlayerCareerHigh, error) {
	query := `
		WITH career_highs AS (
		  SELECT 
		    player_id,
		    'min' as stat_name,
		    min as stat_value,
		    game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY min DESC, game_id DESC) as rn
		  FROM player_game_logs
		  WHERE player_id = $1 AND min IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'fgm', fgm, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY fgm DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND fgm IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'fga', fga, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY fga DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND fga IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'fg3m', fg3m, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY fg3m DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND fg3m IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'fg3a', fg3a, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY fg3a DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND fg3a IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'ftm', ftm, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY ftm DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND ftm IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'fta', fta, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY fta DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND fta IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'oreb', oreb, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY oreb DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND oreb IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'dreb', dreb, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY dreb DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND dreb IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'reb', reb, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY reb DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND reb IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'ast', ast, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY ast DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND ast IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'stl', stl, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY stl DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND stl IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'blk', blk, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY blk DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND blk IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'tov', tov, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY tov DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND tov IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'pf', pf, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY pf DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND pf IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'pts', pts, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY pts DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND pts IS NOT NULL
		  
		  UNION ALL
		  
		  SELECT player_id, 'plus_minus', plus_minus, game_id,
		    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY plus_minus DESC, game_id DESC)
		  FROM player_game_logs WHERE player_id = $1 AND plus_minus IS NOT NULL
		)
		SELECT 
		  ch.stat_name,
		  ch.stat_value as career_high,
		  g.game_date,
		  g.game_id,
		  ht.abbreviation as home_team_abbr,
		  at.abbreviation as away_team_abbr
		FROM career_highs ch
		JOIN games g ON ch.game_id = g.game_id
		JOIN teams ht ON g.home_team_id = ht.team_id
		JOIN teams at ON g.away_team_id = at.team_id
		WHERE ch.rn = 1
		ORDER BY ch.stat_name`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, playerID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute query: %w", err)
	}
	defer rows.Close()

	var careerHighs []models.PlayerCareerHigh
	for rows.Next() {
		var careerHigh models.PlayerCareerHigh
		err := rows.Scan(
			&careerHigh.StatName,
			&careerHigh.CareerHigh,
			&careerHigh.GameDate,
			&careerHigh.GameID,
			&careerHigh.HomeTeamAbbr,
			&careerHigh.AwayTeamAbbr,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}
		careerHighs = append(careerHighs, careerHigh)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return careerHighs, nil
}

func (r *PlayerRepository) GetPlayerTopPerformances(playerID int64) ([]models.PlayerTopPerformance, error) {
	query := `
		SELECT 
		  pgl.game_id,
		  g.game_date,
		  ht.abbreviation as home_team_abbr,
		  at.abbreviation as away_team_abbr,
		  g.home_score,
		  g.away_score,
		  pgl.pts,
		  pgl.ast,
		  pgl.reb,
		  pgl.stl,
		  pgl.blk,
		  (COALESCE(pgl.pts, 0) + 
		   COALESCE(pgl.ast, 0) + 
		   COALESCE(pgl.reb, 0) + 
		   COALESCE(pgl.stl, 0) + 
		   COALESCE(pgl.blk, 0)) as performance_score,
		  pgl.min,
		  pgl.fgm,
		  pgl.fga,
		  pgl.fg_pct,
		  pgl.fg3m,
		  pgl.fg3a,
		  pgl.fg3_pct,
		  pgl.ftm,
		  pgl.fta,
		  pgl.ft_pct,
		  pgl.oreb,
		  pgl.dreb,
		  pgl.tov,
		  pgl.pf,
		  pgl.wl,
		  pgl.starter,
		  rating.rating
		FROM player_game_logs pgl
		JOIN games g ON pgl.game_id = g.game_id
		JOIN teams ht ON g.home_team_id = ht.team_id
		JOIN teams at ON g.away_team_id = at.team_id
		-- player_game_ratings is keyed on (game_id, player_id, formula_version), so
		-- the lateral picks the newest version and yields at most one row. Inner
		-- rather than LEFT: the rating is the ranking, so an unrated game has no
		-- place in the list.
		JOIN LATERAL (
			SELECT r.rating, r.raw_score
			FROM player_game_ratings r
			WHERE r.game_id = pgl.game_id AND r.player_id = pgl.player_id
			ORDER BY r.formula_version DESC
			LIMIT 1
		) rating ON true
		WHERE pgl.player_id = $1
		-- rating tops out at 10.0, so a star's best games tie there. raw_score is
		-- the same metric uncapped, which orders those ties by merit instead of by
		-- recency.
		ORDER BY rating.rating DESC, rating.raw_score DESC, g.game_date DESC
		LIMIT 25`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, playerID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute query: %w", err)
	}
	defer rows.Close()

	var performances []models.PlayerTopPerformance
	for rows.Next() {
		var performance models.PlayerTopPerformance
		err := rows.Scan(
			&performance.GameID,
			&performance.GameDate,
			&performance.HomeTeamAbbr,
			&performance.AwayTeamAbbr,
			&performance.HomeTeamScore,
			&performance.AwayTeamScore,
			&performance.Pts,
			&performance.Ast,
			&performance.Reb,
			&performance.Stl,
			&performance.Blk,
			&performance.PerformanceScore,
			&performance.Min,
			&performance.FGM,
			&performance.FGA,
			&performance.FGPct,
			&performance.FG3M,
			&performance.FG3A,
			&performance.FG3Pct,
			&performance.FTM,
			&performance.FTA,
			&performance.FTPct,
			&performance.OReb,
			&performance.DReb,
			&performance.Tov,
			&performance.PF,
			&performance.WL,
			&performance.Starter,
			&performance.SixManRating,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}
		performances = append(performances, performance)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return performances, nil
}

func (r *PlayerRepository) GetPlayerTopSeasons(playerID int64) ([]models.PlayerTopSeason, error) {
	query := `
		SELECT 
		    player_id,
		    season_id,
		    team_abbreviation,
		    player_age,
		    gp,
		    gs,
		    ROUND(min::NUMERIC / NULLIF(gp, 0), 1) AS mpg,
		    fg_pct,
		    fg3_pct,
		    ft_pct,
		    ROUND(oreb::NUMERIC / NULLIF(gp, 0), 1) AS orpg,
		    ROUND(dreb::NUMERIC / NULLIF(gp, 0), 1) AS drpg,
		    ROUND(reb::NUMERIC / NULLIF(gp, 0), 1) AS rpg,
		    ROUND(ast::NUMERIC / NULLIF(gp, 0), 1) AS apg,
		    ROUND(stl::NUMERIC / NULLIF(gp, 0), 1) AS spg,
		    ROUND(blk::NUMERIC / NULLIF(gp, 0), 1) AS bpg,
		    ROUND(tov::NUMERIC / NULLIF(gp, 0), 1) AS topg,
		    ROUND(pf::NUMERIC / NULLIF(gp, 0), 1) AS pfpg,
		    ROUND(pts::NUMERIC / NULLIF(gp, 0), 1) AS ppg,
		    ROUND(
		        COALESCE(pts::NUMERIC / NULLIF(gp, 0), 0) + 
		        COALESCE(reb::NUMERIC / NULLIF(gp, 0), 0) + 
		        COALESCE(ast::NUMERIC / NULLIF(gp, 0), 0) + 
		        COALESCE(stl::NUMERIC / NULLIF(gp, 0), 0) + 
		        COALESCE(blk::NUMERIC / NULLIF(gp, 0), 0),
		        2
		    ) AS fantasy_ppg
		FROM 
		    season_averages
		WHERE 
		    player_id = $1
		    AND gp > 0
		    AND team_id IS NOT NULL
		    AND season_id <= ` + strconv.Itoa(currentSeason) + `
		ORDER BY 
		    season_id DESC`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, playerID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute query: %w", err)
	}
	defer rows.Close()

	var topSeasons []models.PlayerTopSeason
	for rows.Next() {
		var season models.PlayerTopSeason
		err := rows.Scan(
			&season.PlayerID,
			&season.SeasonID,
			&season.TeamAbbreviation,
			&season.PlayerAge,
			&season.GP,
			&season.GS,
			&season.MPG,
			&season.FGPct,
			&season.FG3Pct,
			&season.FTPct,
			&season.ORPG,
			&season.DRPG,
			&season.RPG,
			&season.APG,
			&season.SPG,
			&season.BPG,
			&season.TOPG,
			&season.PFPG,
			&season.PPG,
			&season.FantasyPPG,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}
		topSeasons = append(topSeasons, season)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return topSeasons, nil
}

func (r *PlayerRepository) GetPlayerCareerTotals(playerID int64) (*models.PlayerCareerTotals, error) {
	query := `
		SELECT 
		    player_id,
		    COUNT(DISTINCT season_id)::integer AS seasons_played,
		    COUNT(*)::integer AS total_team_seasons,
		    SUM(gp)::integer AS total_gp,
		    SUM(gs)::integer AS total_gs,
		    SUM(min)::integer AS total_min,
		    SUM(pts)::integer AS total_pts,
		    SUM(reb)::integer AS total_reb,
		    SUM(ast)::integer AS total_ast,
		    SUM(stl)::integer AS total_stl,
		    SUM(blk)::integer AS total_blk,
		    SUM(tov)::integer AS total_tov,
		    SUM(pf)::integer AS total_pf,
		    SUM(oreb)::integer AS total_oreb,
		    SUM(dreb)::integer AS total_dreb,
		    ROUND(SUM(pts)::NUMERIC / NULLIF(SUM(gp), 0), 1) AS career_ppg,
		    ROUND(SUM(reb)::NUMERIC / NULLIF(SUM(gp), 0), 1) AS career_rpg,
		    ROUND(SUM(ast)::NUMERIC / NULLIF(SUM(gp), 0), 1) AS career_apg,
		    ROUND(SUM(stl)::NUMERIC / NULLIF(SUM(gp), 0), 1) AS career_spg,
		    ROUND(SUM(blk)::NUMERIC / NULLIF(SUM(gp), 0), 1) AS career_bpg
		FROM 
		    season_averages
		WHERE 
		    player_id = $1
		    AND team_id IS NOT NULL
		GROUP BY 
		    player_id`

	ctx := context.Background()
	row := r.db.QueryRowContext(ctx, query, playerID)

	var careerTotals models.PlayerCareerTotals
	err := row.Scan(
		&careerTotals.PlayerID,
		&careerTotals.SeasonsPlayed,
		&careerTotals.TotalTeamSeasons,
		&careerTotals.TotalGP,
		&careerTotals.TotalGS,
		&careerTotals.TotalMin,
		&careerTotals.TotalPts,
		&careerTotals.TotalReb,
		&careerTotals.TotalAst,
		&careerTotals.TotalStl,
		&careerTotals.TotalBlk,
		&careerTotals.TotalTov,
		&careerTotals.TotalPF,
		&careerTotals.TotalOReb,
		&careerTotals.TotalDReb,
		&careerTotals.CareerPPG,
		&careerTotals.CareerRPG,
		&careerTotals.CareerAPG,
		&careerTotals.CareerSPG,
		&careerTotals.CareerBPG,
	)
	if err != nil {
		if err == sql.ErrNoRows {
			return nil, nil
		}
		log.Printf("[GetPlayerCareerTotals] Row scan error: %v", err)
		return nil, fmt.Errorf("failed to scan row: %w", err)
	}

	return &careerTotals, nil
}

func (r *PlayerRepository) GetPlayerDisciplinary(playerID int64) ([]models.PlayerDisciplinary, error) {
	query := `
		SELECT date, notes 
		FROM disciplinary 
		WHERE player_id = $1`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, playerID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute query: %w", err)
	}
	defer rows.Close()

	var disciplinaryRecords []models.PlayerDisciplinary
	for rows.Next() {
		var record models.PlayerDisciplinary
		err := rows.Scan(
			&record.Date,
			&record.Notes,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}
		disciplinaryRecords = append(disciplinaryRecords, record)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return disciplinaryRecords, nil
}

// GetPlayerSeasonAwards returns every award a player earned in one season.
//
// Matching is on season_id because the season text is inconsistent. Awards
// with no season_id (such as Hall of Fame induction) are excluded.
func (r *PlayerRepository) GetPlayerSeasonAwards(playerID int64, seasonID int) ([]models.PlayerSeasonAward, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT award_title, COALESCE(award_team_number, 0), COALESCE(season, '')
		FROM player_awards
		WHERE player_id = $1 AND season_id = $2
		ORDER BY award_title, award_team_number`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, playerID, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute player season awards query: %w", err)
	}
	defer rows.Close()

	// Non-nil so a player with no awards serializes as [] rather than null.
	awards := []models.PlayerSeasonAward{}
	for rows.Next() {
		var title, season string
		var teamNumber int16
		if err := rows.Scan(&title, &teamNumber, &season); err != nil {
			return nil, fmt.Errorf("failed to scan player season award: %w", err)
		}

		award := models.PlayerSeasonAward{
			AwardTitle: models.AwardDisplayName(title, teamNumber),
			Category:   models.AwardCategory(title, teamNumber),
			Season:     season,
		}
		if teamNumber != 0 {
			n := teamNumber
			award.TeamNumber = &n
		}
		awards = append(awards, award)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return awards, nil
}

func (r *PlayerRepository) GetPlayerCurrentTeam(playerID int64) (*models.PlayerCurrentTeam, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT 
			r.team_id,
			t.abbreviation,
			t.nickname
		FROM team_rosters r
		JOIN teams t ON t.team_id = r.team_id 
		WHERE r.player_id = $1 AND r.season_id = ` + strconv.Itoa(currentSeason)

	ctx := context.Background()
	row := r.db.QueryRowContext(ctx, query, playerID)

	var currentTeam models.PlayerCurrentTeam
	err := row.Scan(
		&currentTeam.TeamID,
		&currentTeam.TeamAbbreviation,
		&currentTeam.TeamNickname,
	)
	if err != nil {
		if err == sql.ErrNoRows {
			return nil, nil
		}
		log.Printf("[GetPlayerCurrentTeam] Row scan error: %v", err)
		return nil, fmt.Errorf("failed to scan row: %w", err)
	}

	return &currentTeam, nil
}

func (r *PlayerRepository) GetPlayerRecentSeason(playerID int64) (*models.PlayerRecentSeason, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT 
			season_id, 
			gp as games_played, 
			ROUND(pts::DECIMAL / gp, 1) as points_per_game, 
			ROUND(ast::DECIMAL / gp, 1) as assists_per_game, 
			ROUND((oreb + dreb)::DECIMAL / gp, 1) AS rebounds_per_game
		FROM season_averages 
		WHERE player_id = $1
		ORDER BY season_id DESC
		LIMIT 1`

	ctx := context.Background()
	row := r.db.QueryRowContext(ctx, query, playerID)

	var recentSeason models.PlayerRecentSeason
	err := row.Scan(
		&recentSeason.SeasonID,
		&recentSeason.GamesPlayed,
		&recentSeason.PointsPerGame,
		&recentSeason.AssistsPerGame,
		&recentSeason.ReboundsPerGame,
	)
	if err != nil {
		if err == sql.ErrNoRows {
			return nil, nil
		}
		return nil, fmt.Errorf("failed to scan row: %w", err)
	}

	return &recentSeason, nil
}

func (r *PlayerRepository) GetPlayerShotChartByGame(playerID int64, gameID int64) ([]models.PlayerGameShotChart, error) {
	qb := r.client.From("shot_chart").Select("period, minutes_remaining, seconds_remaining, shot_distance, loc_x, loc_y, shot_made_flag", "1", false)
	qb.Eq("player_id", strconv.FormatInt(playerID, 10))
	qb.Eq("game_id", strconv.FormatInt(gameID, 10))

	var shots []models.PlayerGameShotChart
	data, _, err := qb.Execute()

	if err != nil {
		return nil, err
	}

	err = json.Unmarshal(data, &shots)

	if err != nil {
		return nil, fmt.Errorf("failed to unmarshal player award data: %w", err)
	}

	return shots, nil
}

func (r *PlayerRepository) GetPlayerCurrentInjury(playerID int64) (*models.PlayerCurrentInjury, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `SELECT status, return_date, description FROM current_injuries WHERE player_id = $1 LIMIT 1`

	ctx := context.Background()
	row := r.db.QueryRowContext(ctx, query, playerID)

	var injury models.PlayerCurrentInjury
	var returnDate sql.NullString
	var description sql.NullString

	err := row.Scan(&injury.Status, &returnDate, &description)
	if err != nil {
		if err == sql.ErrNoRows {
			return nil, nil
		}
		log.Printf("[GetPlayerCurrentInjury] Error scanning row: %v", err)
		return nil, fmt.Errorf("failed to scan row: %w", err)
	}

	if returnDate.Valid {
		injury.ReturnDate = &returnDate.String
	}
	if description.Valid {
		injury.Description = &description.String
	}

	return &injury, nil
}
