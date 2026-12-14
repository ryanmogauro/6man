package repository

import (
	"context"
	"database/sql"
	"fmt"

	"github.com/ryanmogauro/6man/api/internal/models"
	sp "github.com/supabase-community/supabase-go"
)

type StatsRepository struct {
	client *sp.Client
	db     *sql.DB
}

func NewStatsRepository(client *sp.Client, db *sql.DB) *StatsRepository {
	return &StatsRepository{client: client, db: db}
}

func (r *StatsRepository) DB() *sql.DB {
	return r.db
}

// GetStatLeadersByYear retrieves top 3 players for various stat categories for a given year
func (r *StatsRepository) GetStatLeadersByYear(year int) ([]models.StatLeader, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	query := `
WITH player_averages AS (
    SELECT 
        pgl.player_id,
        p.full_name,
        t.abbreviation AS team_abbr,
        COUNT(*) AS games_played,
        ROUND(AVG(pgl.pts)::numeric, 1) AS ppg,
        ROUND(AVG(pgl.ast)::numeric, 1) AS apg,
        ROUND(AVG(pgl.reb)::numeric, 1) AS rpg,
        ROUND(AVG(pgl.stl)::numeric, 1) AS spg,
        ROUND(AVG(pgl.blk)::numeric, 1) AS bpg,
        ROUND(AVG(pgl.tov)::numeric, 1) AS topg,
        ROUND(AVG(pgl.fga)::numeric, 1) AS fgapg,
        ROUND(AVG(pgl.fg3a)::numeric, 1) AS fg3apg,
        ROUND(AVG(pgl.fta)::numeric, 1) AS ftapg,
        SUM(pgl.fga) AS total_fga,
        SUM(pgl.fg3a) AS total_fg3a,
        SUM(pgl.fta) AS total_fta,
        ROUND((SUM(pgl.fgm)::numeric / NULLIF(SUM(pgl.fga), 0)) * 100, 1) AS fg_pct,
        ROUND((SUM(pgl.fg3m)::numeric / NULLIF(SUM(pgl.fg3a), 0)) * 100, 1) AS fg3_pct,
        ROUND((SUM(pgl.ftm)::numeric / NULLIF(SUM(pgl.fta), 0)) * 100, 1) AS ft_pct,
        ROUND((SUM(pgl.pts)::numeric / NULLIF(2 * (SUM(pgl.fga) + 0.44 * SUM(pgl.fta)), 0)) * 100, 1) AS ts_pct
    FROM player_game_logs pgl
    JOIN games g ON g.game_id = pgl.game_id
    JOIN players p ON p.player_id = pgl.player_id
    LEFT JOIN team_rosters tr ON tr.player_id = pgl.player_id AND tr.season_id = $1
    LEFT JOIN teams t ON t.team_id = tr.team_id
    WHERE g.status = 'Final'
      AND g.season_id = $1
    GROUP BY pgl.player_id, p.full_name, t.abbreviation
    HAVING COUNT(*) >= 8
)
SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           'Points Per Game' AS description, 
           ppg AS value,
           ROW_NUMBER() OVER (ORDER BY ppg DESC) AS rank
    FROM player_averages
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           'Assists Per Game' AS description, 
           apg AS value,
           ROW_NUMBER() OVER (ORDER BY apg DESC) AS rank
    FROM player_averages
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           'Rebounds Per Game' AS description, 
           rpg AS value,
           ROW_NUMBER() OVER (ORDER BY rpg DESC) AS rank
    FROM player_averages
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           'Steals Per Game' AS description, 
           spg AS value,
           ROW_NUMBER() OVER (ORDER BY spg DESC) AS rank
    FROM player_averages
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           'Blocks Per Game' AS description, 
           bpg AS value,
           ROW_NUMBER() OVER (ORDER BY bpg DESC) AS rank
    FROM player_averages
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           'Turnovers Per Game' AS description, 
           topg AS value,
           ROW_NUMBER() OVER (ORDER BY topg DESC) AS rank
    FROM player_averages
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           'FGA Per Game' AS description, 
           fgapg AS value,
           ROW_NUMBER() OVER (ORDER BY fgapg DESC) AS rank
    FROM player_averages
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           '3PFGA Per Game' AS description, 
           fg3apg AS value,
           ROW_NUMBER() OVER (ORDER BY fg3apg DESC) AS rank
    FROM player_averages
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           'FTA Per Game' AS description, 
           ftapg AS value,
           ROW_NUMBER() OVER (ORDER BY ftapg DESC) AS rank
    FROM player_averages
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           'FG%' AS description, 
           fg_pct AS value,
           ROW_NUMBER() OVER (ORDER BY fg_pct DESC) AS rank
    FROM player_averages
    WHERE total_fga >= games_played * 5
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           '3PFG%' AS description, 
           fg3_pct AS value,
           ROW_NUMBER() OVER (ORDER BY fg3_pct DESC) AS rank
    FROM player_averages
    WHERE total_fg3a >= games_played * 2
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           'FT%' AS description, 
           ft_pct AS value,
           ROW_NUMBER() OVER (ORDER BY ft_pct DESC) AS rank
    FROM player_averages
    WHERE total_fta >= games_played * 2
) sub WHERE rank <= 3

UNION ALL

SELECT player_id, full_name, team_abbr, description, value, rank
FROM (
    SELECT player_id, full_name, team_abbr,
           'TS%' AS description, 
           ts_pct AS value,
           ROW_NUMBER() OVER (ORDER BY ts_pct DESC) AS rank
    FROM player_averages
    WHERE total_fga >= games_played * 5
) sub WHERE rank <= 3

ORDER BY description, rank;`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute stat leaders query: %w", err)
	}
	defer rows.Close()

	var statLeaders []models.StatLeader
	for rows.Next() {
		var leader models.StatLeader
		err := rows.Scan(
			&leader.PlayerID,
			&leader.FullName,
			&leader.TeamAbbr,
			&leader.Description,
			&leader.Value,
			&leader.Rank,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan stat leader: %w", err)
		}
		statLeaders = append(statLeaders, leader)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return statLeaders, nil
}

// GetTopPPG retrieves top 30 players by points per game for a given year
func (r *StatsRepository) GetTopPPG(year int) ([]models.PlayerStatRanking, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	query := `
		SELECT 
			pgl.player_id,
			p.full_name,
			COUNT(*) AS games_played,
			ROUND(AVG(pgl.pts)::numeric, 1) AS value
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN players p ON p.player_id = pgl.player_id
		WHERE g.status = 'Final'
		  AND g.season_id = $1
		GROUP BY pgl.player_id, p.full_name
		HAVING COUNT(*) >= 8
		ORDER BY value DESC
		LIMIT 30`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute top PPG query: %w", err)
	}
	defer rows.Close()

	var rankings []models.PlayerStatRanking
	for rows.Next() {
		var ranking models.PlayerStatRanking
		err := rows.Scan(
			&ranking.PlayerID,
			&ranking.FullName,
			&ranking.GamesPlayed,
			&ranking.Value,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan player stat ranking: %w", err)
		}
		rankings = append(rankings, ranking)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return rankings, nil
}

// GetTopAPG retrieves top 30 players by assists per game for a given year
func (r *StatsRepository) GetTopAPG(year int) ([]models.PlayerStatRanking, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	query := `
		SELECT 
			pgl.player_id,
			p.full_name,
			COUNT(*) AS games_played,
			ROUND(AVG(pgl.ast)::numeric, 1) AS value
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN players p ON p.player_id = pgl.player_id
		WHERE g.status = 'Final'
		  AND g.season_id = $1
		GROUP BY pgl.player_id, p.full_name
		HAVING COUNT(*) >= 8
		ORDER BY value DESC
		LIMIT 30`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute top APG query: %w", err)
	}
	defer rows.Close()

	var rankings []models.PlayerStatRanking
	for rows.Next() {
		var ranking models.PlayerStatRanking
		err := rows.Scan(
			&ranking.PlayerID,
			&ranking.FullName,
			&ranking.GamesPlayed,
			&ranking.Value,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan player stat ranking: %w", err)
		}
		rankings = append(rankings, ranking)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return rankings, nil
}

// GetTopRPG retrieves top 30 players by rebounds per game for a given year
func (r *StatsRepository) GetTopRPG(year int) ([]models.PlayerStatRanking, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	query := `
		SELECT 
			pgl.player_id,
			p.full_name,
			COUNT(*) AS games_played,
			ROUND(AVG(pgl.reb)::numeric, 1) AS value
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN players p ON p.player_id = pgl.player_id
		WHERE g.status = 'Final'
		  AND g.season_id = $1
		GROUP BY pgl.player_id, p.full_name
		HAVING COUNT(*) >= 8
		ORDER BY value DESC
		LIMIT 30`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute top RPG query: %w", err)
	}
	defer rows.Close()

	var rankings []models.PlayerStatRanking
	for rows.Next() {
		var ranking models.PlayerStatRanking
		err := rows.Scan(
			&ranking.PlayerID,
			&ranking.FullName,
			&ranking.GamesPlayed,
			&ranking.Value,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan player stat ranking: %w", err)
		}
		rankings = append(rankings, ranking)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return rankings, nil
}

// GetTopSPG retrieves top 30 players by steals per game for a given year
func (r *StatsRepository) GetTopSPG(year int) ([]models.PlayerStatRanking, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	query := `
		SELECT 
			pgl.player_id,
			p.full_name,
			COUNT(*) AS games_played,
			ROUND(AVG(pgl.stl)::numeric, 1) AS value
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN players p ON p.player_id = pgl.player_id
		WHERE g.status = 'Final'
		  AND g.season_id = $1
		GROUP BY pgl.player_id, p.full_name
		HAVING COUNT(*) >= 8
		ORDER BY value DESC
		LIMIT 30`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute top SPG query: %w", err)
	}
	defer rows.Close()

	var rankings []models.PlayerStatRanking
	for rows.Next() {
		var ranking models.PlayerStatRanking
		err := rows.Scan(
			&ranking.PlayerID,
			&ranking.FullName,
			&ranking.GamesPlayed,
			&ranking.Value,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan player stat ranking: %w", err)
		}
		rankings = append(rankings, ranking)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return rankings, nil
}

// GetTopBPG retrieves top 30 players by blocks per game for a given year
func (r *StatsRepository) GetTopBPG(year int) ([]models.PlayerStatRanking, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	query := `
		SELECT 
			pgl.player_id,
			p.full_name,
			COUNT(*) AS games_played,
			ROUND(AVG(pgl.blk)::numeric, 1) AS value
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN players p ON p.player_id = pgl.player_id
		WHERE g.status = 'Final'
		  AND g.season_id = $1
		GROUP BY pgl.player_id, p.full_name
		HAVING COUNT(*) >= 8
		ORDER BY value DESC
		LIMIT 30`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute top BPG query: %w", err)
	}
	defer rows.Close()

	var rankings []models.PlayerStatRanking
	for rows.Next() {
		var ranking models.PlayerStatRanking
		err := rows.Scan(
			&ranking.PlayerID,
			&ranking.FullName,
			&ranking.GamesPlayed,
			&ranking.Value,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan player stat ranking: %w", err)
		}
		rankings = append(rankings, ranking)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return rankings, nil
}

// GetTopTOPG retrieves top 30 players by turnovers per game for a given year
func (r *StatsRepository) GetTopTOPG(year int) ([]models.PlayerStatRanking, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	query := `
		SELECT 
			pgl.player_id,
			p.full_name,
			COUNT(*) AS games_played,
			ROUND(AVG(pgl.tov)::numeric, 1) AS value
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN players p ON p.player_id = pgl.player_id
		WHERE g.status = 'Final'
		  AND g.season_id = $1
		GROUP BY pgl.player_id, p.full_name
		HAVING COUNT(*) >= 8
		ORDER BY value DESC
		LIMIT 30`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute top TOPG query: %w", err)
	}
	defer rows.Close()

	var rankings []models.PlayerStatRanking
	for rows.Next() {
		var ranking models.PlayerStatRanking
		err := rows.Scan(
			&ranking.PlayerID,
			&ranking.FullName,
			&ranking.GamesPlayed,
			&ranking.Value,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan player stat ranking: %w", err)
		}
		rankings = append(rankings, ranking)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return rankings, nil
}

// GetTopFGAPG retrieves top 30 players by field goal attempts per game for a given year
func (r *StatsRepository) GetTopFGAPG(year int) ([]models.PlayerStatRanking, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	query := `
		SELECT 
			pgl.player_id,
			p.full_name,
			COUNT(*) AS games_played,
			ROUND(AVG(pgl.fga)::numeric, 1) AS value
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN players p ON p.player_id = pgl.player_id
		WHERE g.status = 'Final'
		  AND g.season_id = $1
		GROUP BY pgl.player_id, p.full_name
		HAVING COUNT(*) >= 8
		ORDER BY value DESC
		LIMIT 30`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute top FGAPG query: %w", err)
	}
	defer rows.Close()

	var rankings []models.PlayerStatRanking
	for rows.Next() {
		var ranking models.PlayerStatRanking
		err := rows.Scan(
			&ranking.PlayerID,
			&ranking.FullName,
			&ranking.GamesPlayed,
			&ranking.Value,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan player stat ranking: %w", err)
		}
		rankings = append(rankings, ranking)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return rankings, nil
}

// GetTop3FGAPG retrieves top 30 players by 3-point field goal attempts per game for a given year
func (r *StatsRepository) GetTop3FGAPG(year int) ([]models.PlayerStatRanking, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	query := `
		SELECT 
			pgl.player_id,
			p.full_name,
			COUNT(*) AS games_played,
			ROUND(AVG(pgl.fg3a)::numeric, 1) AS value
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN players p ON p.player_id = pgl.player_id
		WHERE g.status = 'Final'
		  AND g.season_id = $1
		GROUP BY pgl.player_id, p.full_name
		HAVING COUNT(*) >= 8
		ORDER BY value DESC
		LIMIT 30`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute top 3FGAPG query: %w", err)
	}
	defer rows.Close()

	var rankings []models.PlayerStatRanking
	for rows.Next() {
		var ranking models.PlayerStatRanking
		err := rows.Scan(
			&ranking.PlayerID,
			&ranking.FullName,
			&ranking.GamesPlayed,
			&ranking.Value,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan player stat ranking: %w", err)
		}
		rankings = append(rankings, ranking)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return rankings, nil
}

// GetTopFGP retrieves top 30 players by field goal percentage for a given year
func (r *StatsRepository) GetTopFGP(year int) ([]models.PlayerStatRanking, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	query := `
		SELECT 
			pgl.player_id,
			p.full_name,
			COUNT(*) AS games_played,
			ROUND((SUM(pgl.fgm)::numeric / NULLIF(SUM(pgl.fga), 0)) * 100, 1) AS value
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN players p ON p.player_id = pgl.player_id
		WHERE g.status = 'Final'
		  AND g.season_id = $1
		GROUP BY pgl.player_id, p.full_name
		HAVING COUNT(*) >= 8
		   AND SUM(pgl.fga) >= COUNT(*) * 5
		ORDER BY value DESC
		LIMIT 30`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute top FGP query: %w", err)
	}
	defer rows.Close()

	var rankings []models.PlayerStatRanking
	for rows.Next() {
		var ranking models.PlayerStatRanking
		err := rows.Scan(
			&ranking.PlayerID,
			&ranking.FullName,
			&ranking.GamesPlayed,
			&ranking.Value,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan player stat ranking: %w", err)
		}
		rankings = append(rankings, ranking)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return rankings, nil
}

// GetTopFTA retrieves top 30 players by free throw attempts per game for a given year
func (r *StatsRepository) GetTopFTA(year int) ([]models.PlayerStatRanking, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	query := `
		SELECT 
			pgl.player_id,
			p.full_name,
			COUNT(*) AS games_played,
			ROUND(AVG(pgl.fta)::numeric, 1) AS value
		FROM player_game_logs pgl
		JOIN games g ON g.game_id = pgl.game_id
		JOIN players p ON p.player_id = pgl.player_id
		WHERE g.status = 'Final'
		  AND g.season_id = $1
		GROUP BY pgl.player_id, p.full_name
		HAVING COUNT(*) >= 8
		ORDER BY value DESC
		LIMIT 30`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute top FTA query: %w", err)
	}
	defer rows.Close()

	var rankings []models.PlayerStatRanking
	for rows.Next() {
		var ranking models.PlayerStatRanking
		err := rows.Scan(
			&ranking.PlayerID,
			&ranking.FullName,
			&ranking.GamesPlayed,
			&ranking.Value,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan player stat ranking: %w", err)
		}
		rankings = append(rankings, ranking)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return rankings, nil
}
