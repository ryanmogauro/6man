package repository

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"strconv"
	"time"

	"github.com/lib/pq"
	"github.com/ryanmogauro/6man/api/internal/models"
	"github.com/supabase-community/postgrest-go"
	sp "github.com/supabase-community/supabase-go"
)

type TeamRepository struct {
	client *sp.Client
	db     *sql.DB
}

func NewTeamRepository(client *sp.Client, db *sql.DB) *TeamRepository {
	return &TeamRepository{client: client, db: db}
}

func (r *TeamRepository) List(limit int, search string) ([]models.Team, error) {
	selectQuery := `*, arenas(arena_id, arena_name, city, state, capacity, year_opened, address)`

	qb := r.client.From("teams").Select(selectQuery, "1", false)
	if search != "" {
		qb = qb.Ilike("full_name", "%"+search+"%")
	}

	qb = qb.Limit(limit, "")

	var teams []models.Team
	data, _, err := qb.Execute()
	if err != nil {
		return nil, err
	}
	err = json.Unmarshal(data, &teams)
	if err != nil {
		return nil, fmt.Errorf("failed to unmarshal teams data: %w", err)
	}
	return teams, nil
}

func (r *TeamRepository) GetByID(id int64) (*models.Team, error) {
	selectQuery := `*, arenas(arena_id, arena_name, city, state, capacity, year_opened, address)`

	data, _, err := r.client.
		From("teams").Select(selectQuery, "", false).
		Eq("team_id", strconv.FormatInt(id, 10)).
		Single().
		Execute()

	if err != nil {
		if err.Error() == "Postgrest response error: PGRST200: No rows found" {
			return nil, nil
		}
		return nil, fmt.Errorf("failed to execute query for player by ID: %w", err)
	}
	team := models.Team{}
	err = json.Unmarshal(data, &team)
	if err != nil {
		return nil, fmt.Errorf("failed to unmarshal team data: %w", err)
	}
	return &team, nil
}

func (r *TeamRepository) GetLastFiveGames(id int64) ([]models.TeamGame, error) {
	selectQuery := "game_date, game_id, home_team_id, away_team_id, home_score, away_score, home_team:home_team_id(abbreviation, nickname), away_team:away_team_id(abbreviation, nickname)"

	var result []struct {
		GameDate   time.Time `json:"game_date"`
		GameID     int64     `json:"game_id"`
		HomeTeamID int64     `json:"home_team_id"`
		AwayTeamID int64     `json:"away_team_id"`
		HomeScore  *int16    `json:"home_score"`
		AwayScore  *int16    `json:"away_score"`
		HomeTeam   struct {
			Abbreviation string `json:"abbreviation"`
			Nickname     string `json:"nickname"`
		} `json:"home_team"`
		AwayTeam struct {
			Abbreviation string `json:"abbreviation"`
			Nickname     string `json:"nickname"`
		} `json:"away_team"`
	}

	data, _, err := r.client.From("games").
		Select(selectQuery, "", false).
		Or(fmt.Sprintf("home_team_id.eq.%d,away_team_id.eq.%d", id, id), "").
		Eq("status", "Final").
		Order("game_date", &postgrest.OrderOpts{Ascending: false}).
		Limit(5, "").
		Execute()

	if err != nil {
		return nil, err
	}

	if err := json.Unmarshal(data, &result); err != nil {
		return nil, fmt.Errorf("failed to unmarshal team games: %w", err)
	}

	teamGames := make([]models.TeamGame, len(result))
	for i, game := range result {
		teamGames[i] = models.TeamGame{
			GameDate:         game.GameDate,
			GameID:           game.GameID,
			HomeTeamID:       game.HomeTeamID,
			AwayTeamID:       game.AwayTeamID,
			HomeScore:        game.HomeScore,
			AwayScore:        game.AwayScore,
			HomeTeamAbbr:     game.HomeTeam.Abbreviation,
			AwayTeamAbbr:     game.AwayTeam.Abbreviation,
			HomeTeamNickname: game.HomeTeam.Nickname,
			AwayTeamNickname: game.AwayTeam.Nickname,
		}
	}

	return teamGames, nil
}

func (r *TeamRepository) GetTeamRoster(teamID int64, seasonID int) ([]models.TeamRosterPlayer, error) {
	var roster []models.TeamRosterPlayer
	data, _, err := r.client.From("team_rosters").
		Select("season_id, players(player_id, full_name, birth_date, position, jersey, countries(name, iso2))", "", false).
		Eq("team_id", strconv.FormatInt(teamID, 10)).
		Eq("season_id", strconv.Itoa(seasonID)).
		Execute()

	if err != nil {
		return nil, err
	}

	var tempRoster []struct {
		SeasonID int `json:"season_id"`
		Player   struct {
			PlayerID  int64  `json:"player_id"`
			FullName  string `json:"full_name"`
			BirthDate string `json:"birth_date"`
			Position  string `json:"position"`
			Jersey    *int16 `json:"jersey"`
			Country   *struct {
				Name string `json:"name"`
				ISO2 string `json:"iso2"`
			} `json:"countries"`
		} `json:"players"`
	}

	if err := json.Unmarshal(data, &tempRoster); err != nil {
		return nil, fmt.Errorf("failed to unmarshal team roster: %w", err)
	}

	for _, item := range tempRoster {
		player := models.TeamRosterPlayer{
			SeasonID:  item.SeasonID,
			PlayerID:  item.Player.PlayerID,
			FullName:  item.Player.FullName,
			BirthDate: item.Player.BirthDate,
			Position:  item.Player.Position,
			Jersey:    item.Player.Jersey,
		}

		if item.Player.Country != nil {
			player.CountryName = &item.Player.Country.Name
			player.CountryISO2 = &item.Player.Country.ISO2
		}

		roster = append(roster, player)
	}

	return roster, nil
}

// coachTypeRank orders a coaching staff by seniority. Types absent from the
// list sort last, so a value added to coach_history later still appears rather
// than landing in an arbitrary position.
//
// This runs as SQL rather than through PostgREST because PostgREST can only
// order by a plain column, and this ordering is neither alphabetical nor
// numeric.
const coachTypeRank = `
	CASE coach_type
		WHEN 'Head Coach' THEN 1
		WHEN 'Assistant Head Coach' THEN 2
		WHEN 'Associate Head Coach' THEN 3
		WHEN 'Lead Assistant Coach' THEN 4
		WHEN 'Assistant Coach' THEN 5
		WHEN 'Assistant Coach for Player Development' THEN 6
		WHEN 'Advance Scout/Assistant Coach' THEN 7
		WHEN 'Director of Athletic Development' THEN 8
		WHEN 'Strength and Conditioning Coach' THEN 9
		WHEN 'Assistant Coach Strength and Conditioning Coach' THEN 10
		WHEN 'Trainer' THEN 11
		WHEN 'Assistant Trainer' THEN 12
		ELSE 99
	END`

// GetTeamCoaches returns a team's staff for a season, ordered by seniority of
// coach_type and then by name so the result is stable across calls.
func (r *TeamRepository) GetTeamCoaches(teamID int64, seasonID int) ([]models.TeamCoach, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	// Both arguments are integers, so interpolation is injection-safe.
	query := fmt.Sprintf(`
		SELECT coach_name, is_interim, coach_type
		FROM coach_history
		WHERE team_id = %d AND season_id = %d
		ORDER BY`+coachTypeRank+`, coach_name`, teamID, seasonID)

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query)
	if err != nil {
		return nil, fmt.Errorf("failed to execute team coaches query: %w", err)
	}
	defer rows.Close()

	// Non-nil so a team with no staff serializes as [].
	coaches := []models.TeamCoach{}
	for rows.Next() {
		var coach models.TeamCoach
		if err := rows.Scan(
			&coach.CoachName,
			&coach.IsInterim,
			&coach.CoachType,
		); err != nil {
			return nil, fmt.Errorf("failed to scan coach: %w", err)
		}
		coaches = append(coaches, coach)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return coaches, nil
}

func (r *TeamRepository) GetRetiredJerseys(teamID int64) ([]models.RetiredJersey, error) {
	var jerseys []models.RetiredJersey
	data, _, err := r.client.From("retired_jerseys").
		Select("player_id, player_name, year, number", "", false).
		Eq("team_id", strconv.FormatInt(teamID, 10)).
		Execute()

	if err != nil {
		return nil, err
	}

	if err := json.Unmarshal(data, &jerseys); err != nil {
		return nil, fmt.Errorf("failed to unmarshal retired jerseys: %w", err)
	}

	return jerseys, nil
}

func (r *TeamRepository) GetSeasonConferenceRanks(teamID int64) ([]models.TeamSeasonConferenceRank, error) {
	var ranks []models.TeamSeasonConferenceRank
	data, _, err := r.client.From("team_season_results").
		Select("season_id, conf_rank", "", false).
		Eq("team_id", strconv.FormatInt(teamID, 10)).
		Execute()

	if err != nil {
		return nil, err
	}

	if err := json.Unmarshal(data, &ranks); err != nil {
		return nil, fmt.Errorf("failed to unmarshal season conference ranks: %w", err)
	}

	return ranks, nil
}

// currentSeason is the season_id of the season in progress (2026-27). Change
// it to roll the API to the next season.
const currentSeason = 20260

func (r *TeamRepository) GetCurrentSeasonID() int {
	return currentSeason
}

// standingsNeighbourCount is the size of the window returned by
// GetTeamStandings: the team in context plus one neighbour on each side.
const standingsNeighbourCount = 3

// GetTeamStandings returns a window of conference standings centred on the
// given team: normally the team directly above it, the team itself, and the
// team directly below. At the edges the window slides inward instead of
// shrinking, so the top seed returns ranks 1-3 and the bottom seed returns
// n-2..n.
//
// The clamp is done in SQL rather than in Go so the database returns exactly
// the rows wanted:
//
//	lo = GREATEST(1, LEAST(rank - 1, conf_size - 2))
//
// LEAST pulls the window back from the bottom edge, GREATEST pushes it off the
// top edge, and the rows are those with rank in [lo, lo+2]. A conference with
// fewer than three teams simply returns everything it has.
//
// This is raw SQL because it needs a window function over the conference,
// which PostgREST cannot express.
func (r *TeamRepository) GetTeamStandings(teamID int64) ([]models.TeamStandings, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	// Nullable columns are coalesced to zero values.
	query := `
		WITH conference_standings AS (
			SELECT
				s.team_id,
				t.abbreviation,
				t.nickname,
				COALESCE(s.conference, '')            AS conference,
				s.wins,
				s.losses,
				COALESCE(s.playoff_rank, 0)           AS playoff_rank,
				COALESCE(s.conference_games_back, 0)  AS conference_games_back,
				COALESCE(s.last_ten, '')              AS last_ten,
				COUNT(*) OVER ()                      AS conference_size
			FROM standings s
			JOIN teams t ON t.team_id = s.team_id
			WHERE s.season_id = $1
			  AND s.conference = (
				  SELECT conference FROM standings
				  WHERE team_id = $2 AND season_id = $1
			  )
		),
		window_start AS (
			SELECT GREATEST(1, LEAST(playoff_rank - 1, conference_size - $3 + 1)) AS lo
			FROM conference_standings
			WHERE team_id = $2
		)
		SELECT
			cs.team_id, cs.abbreviation, cs.nickname, cs.conference,
			cs.wins, cs.losses, cs.playoff_rank, cs.conference_games_back, cs.last_ten
		FROM conference_standings cs, window_start ws
		WHERE cs.playoff_rank BETWEEN ws.lo AND ws.lo + $3 - 1
		ORDER BY cs.playoff_rank`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, currentSeason, teamID, standingsNeighbourCount)
	if err != nil {
		return nil, fmt.Errorf("failed to execute team standings query: %w", err)
	}
	defer rows.Close()

	// Non-nil so a team with no standings row serializes as [] rather than null.
	standings := []models.TeamStandings{}
	for rows.Next() {
		var s models.TeamStandings
		if err := rows.Scan(
			&s.TeamID,
			&s.Abbreviation,
			&s.Nickname,
			&s.Conference,
			&s.Wins,
			&s.Losses,
			&s.PlayoffRank,
			&s.ConferenceGamesBack,
			&s.LastTen,
		); err != nil {
			return nil, fmt.Errorf("failed to scan team standings: %w", err)
		}
		standings = append(standings, s)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return standings, nil
}

func (r *TeamRepository) GetTeamSeasonGames(teamID int64, season int) ([]models.TeamSeasonGame, error) {
	playoffs := season*10 + 1
	regularSeason := season * 10

	query := `
		SELECT 
		  g.game_id, 
		  g.game_date, 
		  g.home_team_id,
		  g.away_team_id,
		  g.home_score, 
		  g.away_score, 
		  CAST(g.period AS CHAR) AS period,
		  home_team.nickname AS home_team_name,
		  away_team.nickname AS away_team_name,
		  home_team.abbreviation AS home_team_abbr,
		  away_team.abbreviation AS away_team_abbr,
		  g.status,
		  g.clock,
		  g.season_id,
		  g.description
		FROM games g
		JOIN teams away_team ON g.away_team_id = away_team.team_id
		JOIN teams home_team ON g.home_team_id = home_team.team_id
		WHERE (g.season_id = $1 OR g.season_id = $2)
		AND (g.home_team_id = $3 OR g.away_team_id = $3)`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, regularSeason, playoffs, teamID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute query: %w", err)
	}
	defer rows.Close()

	var games []models.TeamSeasonGame
	for rows.Next() {
		var game models.TeamSeasonGame
		var clock sql.NullString
		if err := rows.Scan(
			&game.GameID,
			&game.GameDate,
			&game.HomeTeamID,
			&game.AwayTeamID,
			&game.HomeScore,
			&game.AwayScore,
			&game.Period,
			&game.HomeTeamName,
			&game.AwayTeamName,
			&game.HomeTeamAbbr,
			&game.AwayTeamAbbr,
			&game.Status,
			&clock,
			&game.SeasonID,
			&game.Description,
		); err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}
		if clock.Valid {
			game.Clock = &clock.String
		}
		games = append(games, game)
	}

	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return games, nil
}

// GetStandingsBySeasonID retrieves all standings for a specific season
func (r *TeamRepository) GetStandingsBySeasonID(seasonID int) ([]models.Standing, error) {
	query := `
		SELECT 
			s.id, 
			s.team_id, 
			s.season_id, 
			s.conference, 
			s.playoff_rank, 
			s.conference_record, 
			s.division, 
			s.division_record, 
			s.division_rank, 
			s.wins, 
			s.losses, 
			s.home_record, 
			s.road_record, 
			s.conference_games_back, 
			s.division_games_back, 
			s.created_at, 
			s.updated_at, 
			s.last_ten,
			t.abbreviation,
			t.nickname
		FROM standings s
		JOIN teams t ON s.team_id = t.team_id
		WHERE s.season_id = $1
		ORDER BY s.playoff_rank ASC
	`

	rows, err := r.db.Query(query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to query standings: %w", err)
	}
	defer rows.Close()

	var standings []models.Standing
	for rows.Next() {
		var standing models.Standing
		var conferenceRecord, divisionRecord, homeRecord, roadRecord, conferenceGamesBack, divisionGamesBack, lastTen sql.NullString

		if err := rows.Scan(
			&standing.ID,
			&standing.TeamID,
			&standing.SeasonID,
			&standing.Conference,
			&standing.PlayoffRank,
			&conferenceRecord,
			&standing.Division,
			&divisionRecord,
			&standing.DivisionRank,
			&standing.Wins,
			&standing.Losses,
			&homeRecord,
			&roadRecord,
			&conferenceGamesBack,
			&divisionGamesBack,
			&standing.CreatedAt,
			&standing.UpdatedAt,
			&lastTen,
			&standing.Abbreviation,
			&standing.Nickname,
		); err != nil {
			return nil, fmt.Errorf("failed to scan standing: %w", err)
		}

		standing.ConferenceRecord = conferenceRecord.String
		standing.DivisionRecord = divisionRecord.String
		standing.HomeRecord = homeRecord.String
		standing.RoadRecord = roadRecord.String
		standing.ConferenceGamesBack = conferenceGamesBack.String
		standing.DivisionGamesBack = divisionGamesBack.String
		standing.LastTen = lastTen.String

		standings = append(standings, standing)
	}

	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating standings rows: %w", err)
	}

	return standings, nil
}

// GetTeamDraftHistory retrieves all draft picks for a specific team
func (r *TeamRepository) GetTeamDraftHistory(teamID int64) ([]models.TeamDraftPick, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT player_id, player_name, round_number, overall_pick, season 
		FROM draft_picks 
		WHERE team_id = $1
		ORDER BY overall_pick ASC`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, teamID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute draft history query: %w", err)
	}
	defer rows.Close()

	var draftPicks []models.TeamDraftPick
	for rows.Next() {
		var pick models.TeamDraftPick
		err := rows.Scan(
			&pick.PlayerID,
			&pick.PlayerName,
			&pick.RoundNumber,
			&pick.OverallPick,
			&pick.Season,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan draft pick: %w", err)
		}
		draftPicks = append(draftPicks, pick)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return draftPicks, nil
}

// GetDraftPicksBySeason retrieves all draft picks for a given season
func (r *TeamRepository) GetDraftPicksBySeason(season string) ([]models.DraftPick, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	// season is text, so QuoteLiteral keeps the interpolation injection-safe.
	query := fmt.Sprintf(`
		SELECT dp.id, dp.player_id, dp.season, dp.round_number, dp.round_pick, dp.overall_pick, dp.team_id, dp.player_name, t.abbreviation, dp.organization
		FROM draft_picks dp
		JOIN teams t ON t.team_id = dp.team_id
		WHERE dp.season = %s
		ORDER BY dp.overall_pick`, pq.QuoteLiteral(season))

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query)
	if err != nil {
		return nil, fmt.Errorf("failed to execute draft picks query: %w", err)
	}
	defer rows.Close()

	var draftPicks []models.DraftPick
	for rows.Next() {
		var pick models.DraftPick
		err := rows.Scan(
			&pick.ID,
			&pick.PlayerID,
			&pick.Season,
			&pick.RoundNumber,
			&pick.RoundPick,
			&pick.OverallPick,
			&pick.TeamID,
			&pick.PlayerName,
			&pick.Abbreviation,
			&pick.Organization,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan draft pick: %w", err)
		}
		draftPicks = append(draftPicks, pick)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return draftPicks, nil
}

// GetTeamAwards retrieves all awards (Finals, Conference, Division) for a specific team
func (r *TeamRepository) GetTeamAwards(teamID int64) ([]models.TeamAward, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := fmt.Sprintf(`
		SELECT id, team_id, team_abbreviation, year_awarded, award_type
		FROM team_awards
		WHERE team_id = %d
		ORDER BY year_awarded DESC, award_type`, teamID)

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query)
	if err != nil {
		return nil, fmt.Errorf("failed to execute team awards query: %w", err)
	}
	defer rows.Close()

	var awards []models.TeamAward
	for rows.Next() {
		var award models.TeamAward
		err := rows.Scan(
			&award.ID,
			&award.TeamID,
			&award.TeamAbbreviation,
			&award.YearAwarded,
			&award.AwardType,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan team award: %w", err)
		}
		awards = append(awards, award)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return awards, nil
}

// GetFranchiseLeaders retrieves franchise leaders for a specific team
func (r *TeamRepository) GetFranchiseLeaders(teamID int64) ([]models.FranchiseLeader, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT stat_category, player_id, player_name, stat_total 
		FROM franchise_leaders 
		WHERE team_id = $1`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, teamID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute franchise leaders query: %w", err)
	}
	defer rows.Close()

	var franchiseLeaders []models.FranchiseLeader
	for rows.Next() {
		var leader models.FranchiseLeader
		err := rows.Scan(
			&leader.StatCategory,
			&leader.PlayerID,
			&leader.PlayerName,
			&leader.StatTotal,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan franchise leader: %w", err)
		}
		franchiseLeaders = append(franchiseLeaders, leader)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return franchiseLeaders, nil
}

// GetLeagueStandings retrieves simplified league standings for all teams in a season
func (r *TeamRepository) GetLeagueStandings(seasonID int) ([]models.LeagueStanding, error) {
	if r.db == nil {
		return nil, fmt.Errorf("database connection not initialized")
	}

	query := `
		SELECT 
			t.team_id, 
			t.nickname, 
			t.abbreviation, 
			s.wins,
			s.losses,
			s.conference,
			s.playoff_rank,
			s.conference_record,
			s.conference_games_back,
			s.division, 
			s.division_rank,
			s.division_record,
			s.division_games_back,
			s.last_ten,
			s.home_record,
			s.road_record
		FROM standings s
		JOIN teams t ON s.team_id = t.team_id
		WHERE s.season_id = $1
		ORDER BY s.conference, s.playoff_rank ASC`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, seasonID)
	if err != nil {
		return nil, fmt.Errorf("failed to execute league standings query: %w", err)
	}
	defer rows.Close()

	var standings []models.LeagueStanding
	for rows.Next() {
		var standing models.LeagueStanding
		var playoffRank sql.NullInt32
		var conferenceRecord, conferenceGamesBack, division, divisionRecord, divisionGamesBack, lastTen, homeRecord, roadRecord sql.NullString
		var divisionRank sql.NullInt32

		err := rows.Scan(
			&standing.TeamID,
			&standing.Nickname,
			&standing.Abbreviation,
			&standing.Wins,
			&standing.Losses,
			&standing.Conference,
			&playoffRank,
			&conferenceRecord,
			&conferenceGamesBack,
			&division,
			&divisionRank,
			&divisionRecord,
			&divisionGamesBack,
			&lastTen,
			&homeRecord,
			&roadRecord,
		)
		if err != nil {
			return nil, fmt.Errorf("failed to scan league standing: %w", err)
		}

		if playoffRank.Valid {
			rank := int(playoffRank.Int32)
			standing.PlayoffRank = &rank
		}
		if divisionRank.Valid {
			rank := int(divisionRank.Int32)
			standing.DivisionRank = &rank
		}
		if conferenceRecord.Valid {
			standing.ConferenceRecord = &conferenceRecord.String
		}
		if conferenceGamesBack.Valid {
			standing.ConferenceGamesBack = &conferenceGamesBack.String
		}
		if division.Valid {
			standing.Division = &division.String
		}
		if divisionRecord.Valid {
			standing.DivisionRecord = &divisionRecord.String
		}
		if divisionGamesBack.Valid {
			standing.DivisionGamesBack = &divisionGamesBack.String
		}
		if lastTen.Valid {
			standing.LastTen = &lastTen.String
		}
		if homeRecord.Valid {
			standing.HomeRecord = &homeRecord.String
		}
		if roadRecord.Valid {
			standing.RoadRecord = &roadRecord.String
		}

		standings = append(standings, standing)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return standings, nil
}

// LiveGameLookbehind bounds how long after tip-off a game may be served as the
// current game. A row can be stuck on 'Live' if the poller stops mid-game, and
// a game that has tipped off may still read 'Upcoming'.
const LiveGameLookbehind = 6 * time.Hour

// GetNextGame returns the game in progress for the given team, or the next
// game on its schedule when none is live. It returns (nil, nil) when the team
// has no such game — the end of the schedule, not an error.
//
// Season is deliberately not a parameter. "Next" is a question about the
// calendar rather than about a season, so in the gap between seasons this
// rolls on to the next season's opener instead of returning nothing.
func (r *TeamRepository) GetNextGame(teamID int64) (*models.NextGame, error) {
	// A live game sorts ahead of a scheduled one.
	const query = `
		SELECT
		  g.game_id,
		  g.game_date,
		  g.status,
		  (g.status = 'Live')   AS is_live,
		  (g.home_team_id = $1) AS is_home,
		  g.home_team_id,
		  g.away_team_id,
		  ht.abbreviation  AS home_team_abbr,
		  awt.abbreviation AS away_team_abbr,
		  ht.nickname      AS home_team_nickname,
		  awt.nickname     AS away_team_nickname,
		  g.home_score,
		  g.away_score,
		  g.period,
		  g.clock,
		  g.national_broadcaster,
		  g.description
		FROM games g
		JOIN teams ht  ON ht.team_id  = g.home_team_id
		JOIN teams awt ON awt.team_id = g.away_team_id
		WHERE (g.home_team_id = $1 OR g.away_team_id = $1)
		  AND g.status IN ('Live', 'Upcoming')
		  AND g.game_date >= NOW() - make_interval(secs => $2)
		ORDER BY (g.status <> 'Live'), g.game_date
		LIMIT 1`

	ctx := context.Background()
	row := r.db.QueryRowContext(ctx, query, teamID, LiveGameLookbehind.Seconds())

	var game models.NextGame
	err := row.Scan(
		&game.GameID,
		&game.GameDate,
		&game.Status,
		&game.IsLive,
		&game.IsHome,
		&game.HomeTeamID,
		&game.AwayTeamID,
		&game.HomeTeamAbbr,
		&game.AwayTeamAbbr,
		&game.HomeTeamNickname,
		&game.AwayTeamNickname,
		&game.HomeScore,
		&game.AwayScore,
		&game.Period,
		&game.Clock,
		&game.NationalBroadcaster,
		&game.Description,
	)
	if err != nil {
		if err == sql.ErrNoRows {
			return nil, nil
		}
		return nil, fmt.Errorf("failed to query next game: %w", err)
	}

	return &game, nil
}

// GetTopPlayersBySixMan returns the team's leading players for a season by
// average 6man rating, with points, assists and rebounds per game over the
// same games.
//
// Averages come from player_game_logs so all four cover the same games, and a
// traded player is measured only on games for this team. Ties on rating break
// by games played, then name, for a stable order.
func (r *TeamRepository) GetTopPlayersBySixMan(teamID int64, seasonID, limit int) ([]models.TeamTopPlayer, error) {
	// status LIKE 'Final%' rather than = 'Final': a game that went to overtime
	// is recorded as 'Final/OT' through 'Final/OT5' and counts the same.
	//
	// The lateral takes the newest formula_version per game, matching
	// GetAllSeasonStats and the team aggregate, so a re-rated game is counted
	// once rather than once per version.
	const query = `
		WITH team_games AS (
		    SELECT g.game_id
		    FROM games g
		    WHERE g.season_id = $2
		      AND g.status LIKE 'Final%'
		      AND (g.home_team_id = $1 OR g.away_team_id = $1)
		),
		per_player AS (
		    SELECT
		      pgl.player_id,
		      COUNT(DISTINCT pgl.game_id)::int AS games_played,
		      AVG(r.rating)::numeric AS avg_six_man,
		      AVG(pgl.pts)::numeric  AS ppg,
		      AVG(pgl.ast)::numeric  AS apg,
		      AVG(pgl.reb)::numeric  AS rpg
		    FROM team_games tg
		    JOIN player_game_logs pgl
		      ON pgl.game_id = tg.game_id AND pgl.team_id = $1
		    JOIN LATERAL (
		        SELECT pr.rating
		        FROM player_game_ratings pr
		        WHERE pr.game_id = pgl.game_id AND pr.player_id = pgl.player_id
		        ORDER BY pr.formula_version DESC
		        LIMIT 1
		    ) r ON true
		    GROUP BY pgl.player_id
		)
		SELECT
		  pp.player_id,
		  p.full_name,
		  pp.games_played,
		  ROUND(pp.avg_six_man, 2)::float8 AS avg_six_man,
		  ROUND(pp.ppg, 1)::float8 AS ppg,
		  ROUND(pp.apg, 1)::float8 AS apg,
		  ROUND(pp.rpg, 1)::float8 AS rpg
		FROM per_player pp
		JOIN players p ON p.player_id = pp.player_id
		ORDER BY pp.avg_six_man DESC, pp.games_played DESC, p.full_name
		LIMIT $3`

	ctx := context.Background()
	rows, err := r.db.QueryContext(ctx, query, teamID, seasonID, limit)
	if err != nil {
		return nil, fmt.Errorf("failed to query top players: %w", err)
	}
	defer rows.Close()

	players := []models.TeamTopPlayer{}
	for rows.Next() {
		var p models.TeamTopPlayer
		if err := rows.Scan(
			&p.PlayerID,
			&p.FullName,
			&p.GamesPlayed,
			&p.AvgSixManRating,
			&p.PPG,
			&p.APG,
			&p.RPG,
		); err != nil {
			return nil, fmt.Errorf("failed to scan top player: %w", err)
		}
		players = append(players, p)
	}

	if err = rows.Err(); err != nil {
		return nil, fmt.Errorf("rows iteration error: %w", err)
	}

	return players, nil
}
