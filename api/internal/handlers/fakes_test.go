package handlers

import (
	"context"
	"time"

	"github.com/ryanmogauro/6man/api/internal/models"
)

// fakeTeamStore implements TeamStore. Every method delegates to an optional
// function field, so a test only wires up the calls it cares about and any
// unset method returns zero values.
type fakeTeamStore struct {
	list                     func(int, string) ([]models.Team, error)
	getByID                  func(int64) (*models.Team, error)
	currentSeasonID          func() int
	lastFiveGames            func(int64) ([]models.TeamGame, error)
	seasonConferenceRanks    func(int64) ([]models.TeamSeasonConferenceRank, error)
	teamStandings            func(int64) ([]models.TeamStandings, error)
	teamCoaches              func(int64, int) ([]models.TeamCoach, error)
	teamAwards               func(int64) ([]models.TeamAward, error)
	teamRoster               func(int64, int) ([]models.TeamRosterPlayer, error)
	retiredJerseys           func(int64) ([]models.RetiredJersey, error)
	teamSeasonGames          func(int64, int) ([]models.TeamSeasonGame, error)
	nextGame                 func(int64) (*models.NextGame, error)
	topPlayersBySixMan       func(int64, int, int) ([]models.TeamTopPlayer, error)
	standingsBySeason        func(int) ([]models.Standing, error)
	leagueStandings          func(int) ([]models.LeagueStanding, error)
	teamDraftHistory         func(int64) ([]models.TeamDraftPick, error)
	draftPicksBySeason       func(string) ([]models.DraftPick, error)
	franchiseLeaders         func(int64) ([]models.FranchiseLeader, error)
	draftPicksBySeasonCalled []string // records arguments for assertion
}

func (f *fakeTeamStore) List(limit int, search string) ([]models.Team, error) {
	if f.list != nil {
		return f.list(limit, search)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetByID(id int64) (*models.Team, error) {
	if f.getByID != nil {
		return f.getByID(id)
	}
	return &models.Team{ID: id}, nil
}

func (f *fakeTeamStore) GetCurrentSeasonID() int {
	if f.currentSeasonID != nil {
		return f.currentSeasonID()
	}
	return 20250
}

func (f *fakeTeamStore) GetLastFiveGames(id int64) ([]models.TeamGame, error) {
	if f.lastFiveGames != nil {
		return f.lastFiveGames(id)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetSeasonConferenceRanks(teamID int64) ([]models.TeamSeasonConferenceRank, error) {
	if f.seasonConferenceRanks != nil {
		return f.seasonConferenceRanks(teamID)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetTeamStandings(teamID int64) ([]models.TeamStandings, error) {
	if f.teamStandings != nil {
		return f.teamStandings(teamID)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetTeamCoaches(teamID int64, seasonID int) ([]models.TeamCoach, error) {
	if f.teamCoaches != nil {
		return f.teamCoaches(teamID, seasonID)
	}
	return []models.TeamCoach{}, nil
}

func (f *fakeTeamStore) GetTeamAwards(teamID int64) ([]models.TeamAward, error) {
	if f.teamAwards != nil {
		return f.teamAwards(teamID)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetTeamRoster(teamID int64, seasonID int) ([]models.TeamRosterPlayer, error) {
	if f.teamRoster != nil {
		return f.teamRoster(teamID, seasonID)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetRetiredJerseys(teamID int64) ([]models.RetiredJersey, error) {
	if f.retiredJerseys != nil {
		return f.retiredJerseys(teamID)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetTeamSeasonGames(teamID int64, season int) ([]models.TeamSeasonGame, error) {
	if f.teamSeasonGames != nil {
		return f.teamSeasonGames(teamID, season)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetNextGame(teamID int64) (*models.NextGame, error) {
	if f.nextGame != nil {
		return f.nextGame(teamID)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetTopPlayersBySixMan(teamID int64, seasonID, limit int) ([]models.TeamTopPlayer, error) {
	if f.topPlayersBySixMan != nil {
		return f.topPlayersBySixMan(teamID, seasonID, limit)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetStandingsBySeasonID(seasonID int) ([]models.Standing, error) {
	if f.standingsBySeason != nil {
		return f.standingsBySeason(seasonID)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetLeagueStandings(seasonID int) ([]models.LeagueStanding, error) {
	if f.leagueStandings != nil {
		return f.leagueStandings(seasonID)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetTeamDraftHistory(teamID int64) ([]models.TeamDraftPick, error) {
	if f.teamDraftHistory != nil {
		return f.teamDraftHistory(teamID)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetDraftPicksBySeason(season string) ([]models.DraftPick, error) {
	f.draftPicksBySeasonCalled = append(f.draftPicksBySeasonCalled, season)
	if f.draftPicksBySeason != nil {
		return f.draftPicksBySeason(season)
	}
	return nil, nil
}

func (f *fakeTeamStore) GetFranchiseLeaders(teamID int64) ([]models.FranchiseLeader, error) {
	if f.franchiseLeaders != nil {
		return f.franchiseLeaders(teamID)
	}
	return nil, nil
}

// fakeStatsStore implements StatsStore, recording the year it was called with.
type fakeStatsStore struct {
	ranking  []models.PlayerStatRanking
	leaders  []models.StatLeader
	err      error
	gotYears []int

	teamRanking []models.TeamStatRanking
	teamLeaders []models.TeamStatLeader
	teamErr     error
	gotStats    []string
}

func (f *fakeStatsStore) record(year int) { f.gotYears = append(f.gotYears, year) }

func (f *fakeStatsStore) GetStatLeadersByYear(year int) ([]models.StatLeader, error) {
	f.record(year)
	return f.leaders, f.err
}
func (f *fakeStatsStore) GetTopPPG(year int) ([]models.PlayerStatRanking, error) {
	f.record(year)
	return f.ranking, f.err
}
func (f *fakeStatsStore) GetTopAPG(year int) ([]models.PlayerStatRanking, error) {
	f.record(year)
	return f.ranking, f.err
}
func (f *fakeStatsStore) GetTopRPG(year int) ([]models.PlayerStatRanking, error) {
	f.record(year)
	return f.ranking, f.err
}
func (f *fakeStatsStore) GetTopSPG(year int) ([]models.PlayerStatRanking, error) {
	f.record(year)
	return f.ranking, f.err
}
func (f *fakeStatsStore) GetTopBPG(year int) ([]models.PlayerStatRanking, error) {
	f.record(year)
	return f.ranking, f.err
}
func (f *fakeStatsStore) GetTopTOPG(year int) ([]models.PlayerStatRanking, error) {
	f.record(year)
	return f.ranking, f.err
}
func (f *fakeStatsStore) GetTopFGAPG(year int) ([]models.PlayerStatRanking, error) {
	f.record(year)
	return f.ranking, f.err
}
func (f *fakeStatsStore) GetTop3FGAPG(year int) ([]models.PlayerStatRanking, error) {
	f.record(year)
	return f.ranking, f.err
}
func (f *fakeStatsStore) GetTopFGP(year int) ([]models.PlayerStatRanking, error) {
	f.record(year)
	return f.ranking, f.err
}
func (f *fakeStatsStore) GetTopFTA(year int) ([]models.PlayerStatRanking, error) {
	f.record(year)
	return f.ranking, f.err
}
func (f *fakeStatsStore) GetTeamStatLeadersByYear(year int) ([]models.TeamStatLeader, error) {
	f.record(year)
	if f.teamErr != nil {
		return nil, f.teamErr
	}
	return f.teamLeaders, f.err
}
func (f *fakeStatsStore) GetTeamStatRankings(year int, stat string) ([]models.TeamStatRanking, error) {
	f.record(year)
	f.gotStats = append(f.gotStats, stat)
	if f.teamErr != nil {
		return nil, f.teamErr
	}
	return f.teamRanking, f.err
}
func (f *fakeStatsStore) TeamStatKeys() []string { return []string{"ppg", "6man"} }

// fakeGameStore implements GameStore with just the hooks the tests exercise.
type fakeGameStore struct {
	listByDate func(time.Time) ([]models.GameWithTeams, error)
	getByID    func(int64) (*models.Game, error)
	gotDates   []time.Time

	getGameTeamStats func(gameID int64) (*models.GameTeamStats, error)
}

func (f *fakeGameStore) GetByID(_ context.Context, gameID int64) (*models.Game, error) {
	if f.getByID != nil {
		return f.getByID(gameID)
	}
	return &models.Game{GameID: gameID}, nil
}
func (f *fakeGameStore) ListByDateWithTeams(_ context.Context, date time.Time) ([]models.GameWithTeams, error) {
	f.gotDates = append(f.gotDates, date)
	if f.listByDate != nil {
		return f.listByDate(date)
	}
	return nil, nil
}
func (f *fakeGameStore) PlayerGameLogsByGameID(context.Context, int64, int64) ([]models.PlayerGameLogWithName, error) {
	return nil, nil
}
func (f *fakeGameStore) GetGameTeamStats(_ context.Context, gameID int64) (*models.GameTeamStats, error) {
	if f.getGameTeamStats != nil {
		return f.getGameTeamStats(gameID)
	}
	return &models.GameTeamStats{GameID: gameID}, nil
}
func (f *fakeGameStore) PlayerGameLogsBySeason(context.Context, int, int64) ([]models.PlayerGameLog, error) {
	return nil, nil
}
func (f *fakeGameStore) GetScoreboxByGameID(context.Context, int64) (*models.Scorebox, error) {
	return nil, nil
}
func (f *fakeGameStore) GetPregameOddsByID(context.Context, int64) (*models.PregameOdds, error) {
	return nil, nil
}
func (f *fakeGameStore) GetLiveOddsByGameID(context.Context, int64) (*models.LiveOdds, error) {
	return nil, nil
}
func (f *fakeGameStore) GetGameTeamStandings(context.Context, int64, int64) (*models.GameTeamStandings, error) {
	return nil, nil
}
func (f *fakeGameStore) GetGameMetadata(context.Context, int64) (*models.GameMetadata, error) {
	return nil, nil
}
func (f *fakeGameStore) GetExpectedStarters(context.Context, int64) ([]models.ExpectedStarter, error) {
	return nil, nil
}
func (f *fakeGameStore) GetPlayoffSeriesBySeason(context.Context, int) ([]models.PlayoffSeries, error) {
	return nil, nil
}
func (f *fakeGameStore) TopPerformancesByDate(context.Context, time.Time) ([]models.PlayerGameLogWithName, error) {
	return nil, nil
}
func (f *fakeGameStore) AddGameHighlight(context.Context, int64, string) error { return nil }

// Compile-time assertions that the fakes satisfy the interfaces the handlers use.
var (
	_ TeamStore  = (*fakeTeamStore)(nil)
	_ StatsStore = (*fakeStatsStore)(nil)
	_ GameStore  = (*fakeGameStore)(nil)
)
