package handlers

import (
	"context"
	"time"

	"github.com/ryanmogauro/6man/api/internal/models"
)

// Handlers depend on these interfaces so they can be tested with fakes.

type TeamStore interface {
	List(limit int, search string) ([]models.Team, error)
	GetByID(id int64) (*models.Team, error)
	GetCurrentSeasonID() int
	GetLastFiveGames(id int64) ([]models.TeamGame, error)
	GetSeasonConferenceRanks(teamID int64) ([]models.TeamSeasonConferenceRank, error)
	GetTeamStandings(teamID int64) ([]models.TeamStandings, error)
	GetTeamCoaches(teamID int64, seasonID int) ([]models.TeamCoach, error)
	GetTeamAwards(teamID int64) ([]models.TeamAward, error)
	GetTeamRoster(teamID int64, seasonID int) ([]models.TeamRosterPlayer, error)
	GetRetiredJerseys(teamID int64) ([]models.RetiredJersey, error)
	GetTeamSeasonGames(teamID int64, season int) ([]models.TeamSeasonGame, error)
	GetNextGame(teamID int64) (*models.NextGame, error)
	GetTopPlayersBySixMan(teamID int64, seasonID, limit int) ([]models.TeamTopPlayer, error)
	GetStandingsBySeasonID(seasonID int) ([]models.Standing, error)
	GetLeagueStandings(seasonID int) ([]models.LeagueStanding, error)
	GetTeamDraftHistory(teamID int64) ([]models.TeamDraftPick, error)
	GetDraftPicksBySeason(season string) ([]models.DraftPick, error)
	GetFranchiseLeaders(teamID int64) ([]models.FranchiseLeader, error)
}

type PlayerStore interface {
	List(limit int, search string) ([]models.PlayerSearch, error)
	GetByID(id int64) (*models.Player, error)
	GetAwards(id int64) ([]models.RawPlayerAward, error)
	LastFiveGames(id int64) ([]models.PlayerLastFiveGames, error)
	GetAllSeasonGames(id int64, seasonId int) ([]models.PlayerSeasonGameLog, error)
	GetAllSeasonStats(id int64, seasonId int) (*models.PlayerSeasonStats, error)
	GetPlayerSeasonAwards(playerID int64, seasonID int) ([]models.PlayerSeasonAward, error)
	GetPlayerSeasonOverview(id int64) (*models.PlayerSeasonOverview, error)
	GetPlayerGameLog(playerID int64, gameID int64) (*models.PlayerGameLog, error)
	GetPlayerShotChartByGame(playerID int64, gameID int64) ([]models.PlayerGameShotChart, error)
	GetPlayerCareerHighs(playerID int64) ([]models.PlayerCareerHigh, error)
	GetPlayerCareerTotals(playerID int64) (*models.PlayerCareerTotals, error)
	GetPlayerTopPerformances(playerID int64) ([]models.PlayerTopPerformance, error)
	GetPlayerTopSeasons(playerID int64) ([]models.PlayerTopSeason, error)
	GetPlayerInjuries(playerID int64) ([]models.PlayerInjury, error)
	GetPlayerCurrentInjury(playerID int64) (*models.PlayerCurrentInjury, error)
	GetPlayerDisciplinary(playerID int64) ([]models.PlayerDisciplinary, error)
	GetPlayerMovements(playerID int64) ([]models.PlayerMovement, error)
	GetPlayerTrades(playerID int64) ([]models.PlayerTrade, error)
	GetPlayerCurrentTeam(playerID int64) (*models.PlayerCurrentTeam, error)
	GetPlayerRecentSeason(playerID int64) (*models.PlayerRecentSeason, error)
}

type StatsStore interface {
	GetStatLeadersByYear(year int) ([]models.StatLeader, error)
	GetTopPPG(year int) ([]models.PlayerStatRanking, error)
	GetTopAPG(year int) ([]models.PlayerStatRanking, error)
	GetTopRPG(year int) ([]models.PlayerStatRanking, error)
	GetTopSPG(year int) ([]models.PlayerStatRanking, error)
	GetTopBPG(year int) ([]models.PlayerStatRanking, error)
	GetTopTOPG(year int) ([]models.PlayerStatRanking, error)
	GetTopFGAPG(year int) ([]models.PlayerStatRanking, error)
	GetTop3FGAPG(year int) ([]models.PlayerStatRanking, error)
	GetTopFGP(year int) ([]models.PlayerStatRanking, error)
	GetTopFTA(year int) ([]models.PlayerStatRanking, error)

	GetTeamStatLeadersByYear(year int) ([]models.TeamStatLeader, error)
	GetTeamStatRankings(year int, stat string) ([]models.TeamStatRanking, error)
	TeamStatKeys() []string
}

type GameStore interface {
	GetByID(ctx context.Context, gameID int64) (*models.Game, error)
	ListByDateWithTeams(ctx context.Context, date time.Time) ([]models.GameWithTeams, error)
	PlayerGameLogsByGameID(ctx context.Context, gameID int64, teamID int64) ([]models.PlayerGameLogWithName, error)
	PlayerGameLogsBySeason(ctx context.Context, season int, playerID int64) ([]models.PlayerGameLog, error)
	GetScoreboxByGameID(ctx context.Context, gameID int64) (*models.Scorebox, error)
	GetPregameOddsByID(ctx context.Context, gameID int64) (*models.PregameOdds, error)
	GetLiveOddsByGameID(ctx context.Context, gameID int64) (*models.LiveOdds, error)
	GetGameTeamStandings(ctx context.Context, homeTeamID, awayTeamID int64) (*models.GameTeamStandings, error)
	GetGameMetadata(ctx context.Context, gameID int64) (*models.GameMetadata, error)
	GetExpectedStarters(ctx context.Context, gameID int64) ([]models.ExpectedStarter, error)
	GetGameTeamStats(ctx context.Context, gameID int64) (*models.GameTeamStats, error)
	GetPlayoffSeriesBySeason(ctx context.Context, seasonID int) ([]models.PlayoffSeries, error)
	TopPerformancesByDate(ctx context.Context, date time.Time) ([]models.PlayerGameLogWithName, error)
	AddGameHighlight(ctx context.Context, gameID int64, highlightLink string) error
}

// GameTeamStore is the slice of team data the game handler needs.
type GameTeamStore interface {
	GetLastFiveGames(id int64) ([]models.TeamGame, error)
}
