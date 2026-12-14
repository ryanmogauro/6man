package repository

import (
	"context"
	"fmt"
	"strings"

	"github.com/ryanmogauro/6man/api/internal/models"
)

const teamSeasonAggregate = `
WITH team_games AS (
    SELECT g.game_id, g.home_team_id AS team_id, g.home_score AS pts_for, g.away_score AS pts_against
    FROM games g
    WHERE g.season_id = $1 AND g.status = 'Final'
    UNION ALL
    SELECT g.game_id, g.away_team_id, g.away_score, g.home_score
    FROM games g
    WHERE g.season_id = $1 AND g.status = 'Final'
),
schedule AS (
    SELECT team_id,
           COUNT(*)::int AS gp,
           AVG(pts_against)::numeric AS opp_pts_pg
    FROM team_games
    GROUP BY team_id
),
box AS (
    SELECT tg.team_id,
           COUNT(DISTINCT tg.game_id)::int AS gp_logged,
           SUM(pgl.pts)::numeric  AS pts,
           SUM(pgl.reb)::numeric  AS reb,
           SUM(pgl.ast)::numeric  AS ast,
           SUM(pgl.stl)::numeric  AS stl,
           SUM(pgl.blk)::numeric  AS blk,
           SUM(pgl.tov)::numeric  AS tov,
           SUM(pgl.fgm)::numeric  AS fgm,
           SUM(pgl.fga)::numeric  AS fga,
           SUM(pgl.fg3m)::numeric AS fg3m,
           SUM(pgl.fg3a)::numeric AS fg3a,
           SUM(pgl.ftm)::numeric  AS ftm,
           SUM(pgl.fta)::numeric  AS fta
    FROM team_games tg
    JOIN player_game_logs pgl
      ON pgl.game_id = tg.game_id AND pgl.team_id = tg.team_id
    GROUP BY tg.team_id
),
advanced AS (
    SELECT tg.team_id,
           COUNT(*)::int AS gp_advanced,
           AVG(a.offensive_rating)::numeric AS off_rtg,
           AVG(a.defensive_rating)::numeric AS def_rtg,
           AVG(a.net_rating)::numeric       AS net_rtg,
           AVG(a.pace)::numeric             AS pace
    FROM team_games tg
    JOIN team_stats_advanced a
      ON a.game_id = tg.game_id AND a.team_id = tg.team_id
    GROUP BY tg.team_id
),
ratings AS (
    SELECT tg.team_id,
           COUNT(DISTINCT tg.game_id)::int AS gp_rated,
           AVG(r.rating)::numeric AS avg_six_man
    FROM team_games tg
    JOIN player_game_logs pgl
      ON pgl.game_id = tg.game_id AND pgl.team_id = tg.team_id
    JOIN LATERAL (
        SELECT pr.rating
        FROM player_game_ratings pr
        WHERE pr.game_id = pgl.game_id AND pr.player_id = pgl.player_id
        ORDER BY pr.formula_version DESC
        LIMIT 1
    ) r ON true
    GROUP BY tg.team_id
),
agg AS (
    SELECT
        t.team_id,
        t.nickname     AS team_name,
        t.abbreviation AS team_abbr,
        s.gp,
        b.gp_logged,
        COALESCE(adv.gp_advanced, 0) AS gp_advanced,
        COALESCE(rt.gp_rated, 0)     AS gp_rated,
        b.pts  / NULLIF(b.gp_logged, 0) AS pts_pg,
        s.opp_pts_pg,
        b.reb  / NULLIF(b.gp_logged, 0) AS reb_pg,
        b.ast  / NULLIF(b.gp_logged, 0) AS ast_pg,
        b.stl  / NULLIF(b.gp_logged, 0) AS stl_pg,
        b.blk  / NULLIF(b.gp_logged, 0) AS blk_pg,
        b.tov  / NULLIF(b.gp_logged, 0) AS tov_pg,
        b.fga  / NULLIF(b.gp_logged, 0) AS fga_pg,
        b.fg3a / NULLIF(b.gp_logged, 0) AS fg3a_pg,
        b.fta  / NULLIF(b.gp_logged, 0) AS fta_pg,
        (b.fgm  / NULLIF(b.fga, 0))  * 100 AS fg_pct,
        (b.fg3m / NULLIF(b.fg3a, 0)) * 100 AS fg3_pct,
        (b.ftm  / NULLIF(b.fta, 0))  * 100 AS ft_pct,
        (b.pts / NULLIF(2 * (b.fga + 0.44 * b.fta), 0)) * 100 AS ts_pct,
        ((b.fgm + 0.5 * b.fg3m) / NULLIF(b.fga, 0)) * 100     AS efg_pct,
        adv.off_rtg,
        adv.def_rtg,
        adv.net_rtg,
        adv.pace,
        rt.avg_six_man
    FROM schedule s
    JOIN teams t ON t.team_id = s.team_id
    JOIN box b   ON b.team_id = s.team_id
    LEFT JOIN advanced adv ON adv.team_id = s.team_id
    LEFT JOIN ratings rt   ON rt.team_id  = s.team_id
)`

type teamStatDef struct {
	key         string // URL segment, e.g. "ppg"
	description string // wire description, what the client groups on
	value       string // expression over agg
	games       string // how many games the value covers
	descending  bool   // false where a lower number is the better one
	decimals    int
}

var teamStatDefs = []teamStatDef{
	{"ppg", "Points Per Game", "pts_pg", "gp_logged", true, 1},
	{"oppg", "Opponent Points Per Game", "opp_pts_pg", "gp", false, 1},
	{"apg", "Assists Per Game", "ast_pg", "gp_logged", true, 1},
	{"rpg", "Rebounds Per Game", "reb_pg", "gp_logged", true, 1},
	{"spg", "Steals Per Game", "stl_pg", "gp_logged", true, 1},
	{"bpg", "Blocks Per Game", "blk_pg", "gp_logged", true, 1},
	{"topg", "Turnovers Per Game", "tov_pg", "gp_logged", true, 1},
	{"fgapg", "FGA Per Game", "fga_pg", "gp_logged", true, 1},
	{"3fgapg", "3PFGA Per Game", "fg3a_pg", "gp_logged", true, 1},
	{"ftapg", "FTA Per Game", "fta_pg", "gp_logged", true, 1},
	{"fgp", "FG%", "fg_pct", "gp_logged", true, 1},
	{"fg3p", "3PFG%", "fg3_pct", "gp_logged", true, 1},
	{"ftp", "FT%", "ft_pct", "gp_logged", true, 1},
	{"tsp", "TS%", "ts_pct", "gp_logged", true, 1},
	{"efgp", "eFG%", "efg_pct", "gp_logged", true, 1},
	{"ortg", "Offensive Rating", "off_rtg", "gp_advanced", true, 1},
	{"drtg", "Defensive Rating", "def_rtg", "gp_advanced", false, 1},
	{"nrtg", "Net Rating", "net_rtg", "gp_advanced", true, 1},
	{"pace", "Pace", "pace", "gp_advanced", true, 1},
	{"6man", "Avg 6man Rating", "avg_six_man", "gp_rated", true, 2},
}

func teamStatDefByKey(key string) (teamStatDef, bool) {
	for _, def := range teamStatDefs {
		if def.key == key {
			return def, true
		}
	}
	return teamStatDef{}, false
}

func (r *StatsRepository) TeamStatKeys() []string {
	keys := make([]string, 0, len(teamStatDefs))
	for _, def := range teamStatDefs {
		keys = append(keys, def.key)
	}
	return keys
}

const teamLeadersPerCategory = 3

const teamRankingLimit = 30

func (r *StatsRepository) GetTeamStatLeadersByYear(year int) ([]models.TeamStatLeader, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	seasonID := year * 10

	var branches []string
	for _, def := range teamStatDefs {
		branches = append(branches, fmt.Sprintf(`
SELECT team_id, team_name, team_abbr, description, value, rank
FROM (
    SELECT team_id, team_name, team_abbr,
           '%s' AS description,
           ROUND(%s, %d) AS value,
           ROW_NUMBER() OVER (ORDER BY %s %s) AS rank
    FROM agg
    WHERE %s IS NOT NULL AND %s > 0
) sub WHERE rank <= %d`,
			strings.ReplaceAll(def.description, "'", "''"),
			def.value, def.decimals,
			def.value, orderDirection(def.descending),
			def.value, def.games,
			teamLeadersPerCategory,
		))
	}

	query := teamSeasonAggregate + strings.Join(branches, "\nUNION ALL\n") + "\nORDER BY description, rank;"

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute team stat leaders query: %w", err)
	}
	defer rows.Close()

	var leaders []models.TeamStatLeader
	for rows.Next() {
		var leader models.TeamStatLeader
		err := rows.Scan(
			&leader.TeamID,
			&leader.TeamName,
			&leader.TeamAbbr,
			&leader.Description,
			&leader.Value,
			&leader.Rank,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan team stat leader: %w", err)
		}
		leaders = append(leaders, leader)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return leaders, nil
}

func (r *StatsRepository) GetTeamStatRankings(year int, stat string) ([]models.TeamStatRanking, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	def, ok := teamStatDefByKey(stat)
	if !ok {
		return nil, fmt.Errorf("%w: %q", models.ErrUnknownTeamStat, stat)
	}

	seasonID := year * 10

	query := teamSeasonAggregate + fmt.Sprintf(`
SELECT team_id, team_name, team_abbr, %s AS games_played, ROUND(%s, %d)::float AS value
FROM agg
WHERE %s IS NOT NULL AND %s > 0
ORDER BY value %s
LIMIT %d`,
		def.games,
		def.value, def.decimals,
		def.value, def.games,
		orderDirection(def.descending),
		teamRankingLimit,
	)

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute team %s ranking query: %w", stat, err)
	}
	defer rows.Close()

	var rankings []models.TeamStatRanking
	for rows.Next() {
		var ranking models.TeamStatRanking
		err := rows.Scan(
			&ranking.TeamID,
			&ranking.TeamName,
			&ranking.TeamAbbr,
			&ranking.GamesPlayed,
			&ranking.Value,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan team stat ranking: %w", err)
		}
		rankings = append(rankings, ranking)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return rankings, nil
}

func orderDirection(descending bool) string {
	if descending {
		return "DESC NULLS LAST"
	}
	return "ASC NULLS LAST"
}
