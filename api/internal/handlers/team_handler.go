package handlers

import (
	"log"
	"net/http"
	"strconv"
	"sync"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/ryanmogauro/6man/api/internal/models"
	"github.com/ryanmogauro/6man/api/internal/repository"
)

// topPlayerCount is how many players the team overview's top_players block
// carries, ranked by average 6man rating for the current season.
const topPlayerCount = 3

type TeamHandler struct {
	repo TeamStore
}

func NewTeamHandler(repo TeamStore) *TeamHandler {
	return &TeamHandler{repo: repo}
}

func (h *TeamHandler) ListTeams(c *gin.Context) {
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "100"))
	search := c.Query("search")

	teams, err := h.repo.List(limit, search)

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, teams)
}

func (h *TeamHandler) GetTeamOverView(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid id"})
		return
	}

	var team *models.Team
	var lastFiveGames []models.TeamGame
	var seasonRanks []models.TeamSeasonConferenceRank
	var standings []models.TeamStandings
	var coaches []models.TeamCoach
	var awards []models.TeamAward
	var nextGame *models.NextGame
	var topPlayers []models.TeamTopPlayer

	errChan := make(chan error, 8)
	var wg sync.WaitGroup
	wg.Add(8)

	go func() {
		defer wg.Done()
		var teamErr error
		team, teamErr = h.repo.GetByID(id)
		if teamErr != nil {
			errChan <- teamErr
		}
	}()

	go func() {
		defer wg.Done()
		var gamesErr error
		lastFiveGames, gamesErr = h.repo.GetLastFiveGames(id)
		if gamesErr != nil {
			errChan <- gamesErr
		}
	}()

	go func() {
		defer wg.Done()
		var ranksErr error
		seasonRanks, ranksErr = h.repo.GetSeasonConferenceRanks(id)
		if ranksErr != nil {
			errChan <- ranksErr
		}
	}()

	go func() {
		defer wg.Done()
		var standingsErr error
		standings, standingsErr = h.repo.GetTeamStandings(id)
		if standingsErr != nil {
			errChan <- standingsErr
		}
	}()

	go func() {
		defer wg.Done()
		var coachesErr error
		coaches, coachesErr = h.repo.GetTeamCoaches(id, h.repo.GetCurrentSeasonID())
		if coachesErr != nil {
			errChan <- coachesErr
		}
	}()

	go func() {
		defer wg.Done()
		var awardsErr error
		awards, awardsErr = h.repo.GetTeamAwards(id)
		if awardsErr != nil {
			errChan <- awardsErr
		}
	}()

	go func() {
		defer wg.Done()
		var nextGameErr error
		nextGame, nextGameErr = h.repo.GetNextGame(id)
		if nextGameErr != nil {
			errChan <- nextGameErr
		}
	}()

	go func() {
		defer wg.Done()
		var topPlayersErr error
		topPlayers, topPlayersErr = h.repo.GetTopPlayersBySixMan(
			id, h.repo.GetCurrentSeasonID(), topPlayerCount)
		if topPlayersErr != nil {
			errChan <- topPlayersErr
		}
	}()

	wg.Wait()
	close(errChan)

	for err := range errChan {
		if err != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
			return
		}
	}

	if awards == nil {
		awards = []models.TeamAward{}
	}

	if topPlayers == nil {
		topPlayers = []models.TeamTopPlayer{}
	}

	c.JSON(http.StatusOK, gin.H{
		"team":            team,
		"last_five_games": lastFiveGames,
		"season_ranks":    seasonRanks,
		"standings":       standings,
		"coaches":         coaches,
		"awards":          awards,
		// Null when the team has no game in progress and none scheduled, which
		// is a real state between seasons rather than a missing lookup.
		"next_game":   nextGame,
		"top_players": topPlayers,
	})
}

func (h *TeamHandler) GetTeamRoster(c *gin.Context) {
	teamIDStr := c.Param("id")
	seasonIDStr := c.Param("season")

	teamID, err := strconv.ParseInt(teamIDStr, 10, 64)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid team ID"})
		return
	}

	seasonID, err := strconv.Atoi(seasonIDStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid season ID"})
		return
	}

	roster, err := h.repo.GetTeamRoster(teamID, seasonID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	coaches, err := h.repo.GetTeamCoaches(teamID, seasonID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"roster":  roster,
		"coaches": coaches,
	})
}

func (h *TeamHandler) GetRetiredJerseys(c *gin.Context) {
	teamID, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid team ID"})
		return
	}

	jerseys, err := h.repo.GetRetiredJerseys(teamID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, jerseys)
}

func (h *TeamHandler) GetTeamSeasonGames(c *gin.Context) {
	teamID, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid team ID"})
		return
	}

	season, err := strconv.Atoi(c.Param("season"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid season"})
		return
	}

	games, err := h.repo.GetTeamSeasonGames(teamID, season)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	upcomingGames := []models.TeamSeasonGame{}
	finalGames := []models.TeamSeasonGame{}
	playoffGames := []models.TeamSeasonGame{}
	var liveGame *models.TeamSeasonGame

	// A row can be left stuck on 'Live' if the poller stops mid-game, so only a
	// recent tip-off counts.
	liveCutoff := time.Now().Add(-repository.LiveGameLookbehind)

	for _, game := range games {
		switch normalizeGameStatus(game.Status) {
		case statusUpcoming:
			upcomingGames = append(upcomingGames, game)
		case statusLive:
			if game.GameDate.After(liveCutoff) {
				liveGame = &game
			}
		case statusFinal:
			// Check if season_id ends in 1 (playoff game)
			if game.SeasonID%10 == 1 {
				playoffGames = append(playoffGames, game)
			} else {
				finalGames = append(finalGames, game)
			}
		}
	}

	c.JSON(http.StatusOK, gin.H{
		"live_game":               liveGame,
		"upcoming_regular_season": upcomingGames,
		"past_regular_season":     finalGames,
		"past_playoffs":           playoffGames,
	})
}

func (h *TeamHandler) GetStandingsBySeasonID(c *gin.Context) {
	seasonID, err := strconv.Atoi(c.Param("seasonId"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid season ID"})
		return
	}

	standings, err := h.repo.GetStandingsBySeasonID(seasonID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, standings)
}

func (h *TeamHandler) GetLeagueStandings(c *gin.Context) {
	seasonID, err := strconv.Atoi(c.Param("seasonId"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid season ID"})
		return
	}

	standings, err := h.repo.GetLeagueStandings(seasonID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, standings)
}

func (h *TeamHandler) GetTeamDraftHistory(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		log.Printf("[GetTeamDraftHistory] Error parsing team ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid team id"})
		return
	}

	draftHistory, err := h.repo.GetTeamDraftHistory(id)
	if err != nil {
		log.Printf("[GetTeamDraftHistory] Error getting draft history: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	if len(draftHistory) == 0 {
		c.JSON(http.StatusOK, []models.TeamDraftPick{})
		return
	}

	c.JSON(http.StatusOK, draftHistory)
}

func (h *TeamHandler) GetDraftPicksBySeason(c *gin.Context) {
	season := c.Param("season")
	if _, err := strconv.Atoi(season); err != nil {
		log.Printf("[GetDraftPicksBySeason] Invalid season: %q", season)
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid season"})
		return
	}

	draftPicks, err := h.repo.GetDraftPicksBySeason(season)
	if err != nil {
		log.Printf("[GetDraftPicksBySeason] Error getting draft picks: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	if len(draftPicks) == 0 {
		c.JSON(http.StatusOK, []models.DraftPick{})
		return
	}

	c.JSON(http.StatusOK, draftPicks)
}

func (h *TeamHandler) GetTeamHistory(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		log.Printf("[GetTeamHistory] Error parsing team ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid team id"})
		return
	}

	var retiredJerseys []models.RetiredJersey
	var franchiseLeaders []models.FranchiseLeader

	errChan := make(chan error, 2)
	var wg sync.WaitGroup
	wg.Add(2)

	go func() {
		defer wg.Done()
		var jerseysErr error
		retiredJerseys, jerseysErr = h.repo.GetRetiredJerseys(id)
		if jerseysErr != nil {
			errChan <- jerseysErr
		}
	}()

	go func() {
		defer wg.Done()
		var leadersErr error
		franchiseLeaders, leadersErr = h.repo.GetFranchiseLeaders(id)
		if leadersErr != nil {
			errChan <- leadersErr
		}
	}()

	wg.Wait()
	close(errChan)

	for err := range errChan {
		if err != nil {
			log.Printf("[GetTeamHistory] Error getting team history: %v", err)
			c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
			return
		}
	}

	c.JSON(http.StatusOK, gin.H{
		"retired_jerseys":   retiredJerseys,
		"franchise_leaders": franchiseLeaders,
	})
}
