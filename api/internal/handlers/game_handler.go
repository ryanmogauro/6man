package handlers

import (
	"log"
	"net/http"
	"strconv"
	"sync"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/ryanmogauro/6man/api/internal/models"
)

type GameHandler struct {
	repo     GameStore
	teamRepo GameTeamStore
}

func NewGameHandler(repo GameStore, teamRepo GameTeamStore) *GameHandler {
	return &GameHandler{repo: repo, teamRepo: teamRepo}
}

func (h *GameHandler) ListGames(c *gin.Context) {
	dateStr := c.Query("date")
	if dateStr == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "date parameter is required"})
		return
	}

	date, err := time.Parse("2006-01-02", dateStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid date format"})
		return
	}

	games, err := h.repo.ListByDateWithTeams(c.Request.Context(), date)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}
	c.JSON(http.StatusOK, games)
}

func (h *GameHandler) GetGame(c *gin.Context) {
	gameID := c.Param("id")
	gameIDInt, err := strconv.ParseInt(gameID, 10, 64)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid game_id format"})
		return
	}

	game, err := h.repo.GetByID(c.Request.Context(), gameIDInt)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, game)
}

func (h *GameHandler) GetPlayerGameLogsBySeason(c *gin.Context) {
	season := c.Param("season")
	playerID := c.Param("id")
	playerIDInt, err := strconv.ParseInt(playerID, 10, 64)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid player_id format"})
		return
	}
	seasonInt, err := strconv.Atoi(season)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid season format"})
		return
	}
	playerGameLogs, err := h.repo.PlayerGameLogsBySeason(c.Request.Context(), seasonInt, playerIDInt)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}
	c.JSON(http.StatusOK, playerGameLogs)
}

func (h *GameHandler) GetTopPerforancesByDate(c *gin.Context) {
	dateStr := c.Param("date")
	date, err := time.Parse("01-02", dateStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid date format"})
		return
	}

	playerGameLogs, err := h.repo.TopPerformancesByDate(c.Request.Context(), date)

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}
	c.JSON(http.StatusOK, playerGameLogs)
}

func (h *GameHandler) GetDetailedGamesByID(c *gin.Context) {
	type DetailedGameRequest struct {
		HomeTeamID int64  `json:"home_team_id" binding:"required"`
		AwayTeamID int64  `json:"away_team_id" binding:"required"`
		Status     string `json:"status" binding:"required"`
	}

	var req DetailedGameRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid request body: " + err.Error()})
		return
	}

	gameID := c.Param("id")
	gameIDInt, err := strconv.ParseInt(gameID, 10, 64)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid game_id format"})
		return
	}

	game, err := h.repo.GetByID(c.Request.Context(), gameIDInt)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	metadata, err := h.repo.GetGameMetadata(c.Request.Context(), gameIDInt)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	response := gin.H{
		"game":         game,
		"metadata":     metadata,
		"home_team_id": req.HomeTeamID,
		"away_team_id": req.AwayTeamID,
		"status":       req.Status,
	}

	// Unrecognized statuses get the bare game and metadata response.
	status := normalizeGameStatus(req.Status)
	if status == "" {
		log.Printf("[GetDetailedGamesByID] unrecognized status %q for game %d; returning game and metadata only",
			req.Status, gameIDInt)
	}

	if status == statusLive || status == statusFinal {
		var homeTeamPlayerLogs, awayTeamPlayerLogs []models.PlayerGameLogWithName
		var scorebox *models.Scorebox
		var pregameOdds *models.PregameOdds
		var liveOdds *models.LiveOdds
		var gameTeamStandings *models.GameTeamStandings
		var homeErr, awayErr, scoreboxErr, oddsErr, standingsErr error

		var wg sync.WaitGroup
		wg.Add(5)

		startedCh := make(chan bool, 5)

		go func() {
			defer wg.Done()
			startedCh <- true
			homeTeamPlayerLogs, homeErr = h.repo.PlayerGameLogsByGameID(c.Request.Context(), gameIDInt, req.HomeTeamID)
		}()

		go func() {
			defer wg.Done()
			startedCh <- true
			awayTeamPlayerLogs, awayErr = h.repo.PlayerGameLogsByGameID(c.Request.Context(), gameIDInt, req.AwayTeamID)
		}()

		go func() {
			defer wg.Done()
			startedCh <- true
			scorebox, scoreboxErr = h.repo.GetScoreboxByGameID(c.Request.Context(), gameIDInt)
		}()

		go func() {
			defer wg.Done()
			startedCh <- true
			pregameOdds, oddsErr = h.repo.GetPregameOddsByID(c.Request.Context(), gameIDInt)

			liveOdds, _ = h.repo.GetLiveOddsByGameID(c.Request.Context(), gameIDInt)
		}()

		go func() {
			defer wg.Done()
			startedCh <- true
			gameTeamStandings, standingsErr = h.repo.GetGameTeamStandings(c.Request.Context(), req.HomeTeamID, req.AwayTeamID)

		}()

		for i := 0; i < 5; i++ {
			<-startedCh
		}

		wg.Wait()

		if homeErr != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to fetch home team logs: " + homeErr.Error()})
			return
		}
		if awayErr != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to fetch away team logs: " + awayErr.Error()})
			return
		}
		if scoreboxErr != nil {
			c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to fetch scorebox: " + scoreboxErr.Error()})
			return
		}
		// Odds may not exist, so oddsErr is not fatal.

		response["home_team_player_logs"] = homeTeamPlayerLogs
		response["away_team_player_logs"] = awayTeamPlayerLogs
		response["scorebox"] = scorebox

		if oddsErr == nil && pregameOdds != nil {
			response["pregame_odds"] = pregameOdds
		}

		if liveOdds != nil {
			response["live_odds"] = liveOdds
		}

		if standingsErr == nil && gameTeamStandings != nil {
			response["standings"] = gameTeamStandings
		}
	} else if status == statusUpcoming {
		var pregameOdds *models.PregameOdds
		var gameTeamStandings *models.GameTeamStandings
		var homeTeamLastFive, awayTeamLastFive []models.TeamGame
		var oddsErr, standingsErr, homeLastFiveErr, awayLastFiveErr error

		var wg sync.WaitGroup
		wg.Add(4)

		startedCh := make(chan bool, 4)

		go func() {
			defer wg.Done()
			startedCh <- true
			pregameOdds, oddsErr = h.repo.GetPregameOddsByID(c.Request.Context(), gameIDInt)

		}()

		go func() {
			defer wg.Done()
			startedCh <- true
			gameTeamStandings, standingsErr = h.repo.GetGameTeamStandings(c.Request.Context(), req.HomeTeamID, req.AwayTeamID)

		}()

		go func() {
			defer wg.Done()
			startedCh <- true
			homeTeamLastFive, homeLastFiveErr = h.teamRepo.GetLastFiveGames(req.HomeTeamID)

		}()

		go func() {
			defer wg.Done()
			startedCh <- true
			awayTeamLastFive, awayLastFiveErr = h.teamRepo.GetLastFiveGames(req.AwayTeamID)

		}()

		for i := 0; i < 4; i++ {
			<-startedCh
		}

		wg.Wait()

		if oddsErr == nil && pregameOdds != nil {
			response["pregame_odds"] = pregameOdds
		}

		if standingsErr == nil && gameTeamStandings != nil {
			response["standings"] = gameTeamStandings
		}

		if homeLastFiveErr == nil && homeTeamLastFive != nil {
			if response["last_five_games"] == nil {
				response["last_five_games"] = gin.H{}
			}
			response["last_five_games"].(gin.H)["home_team"] = homeTeamLastFive
		}

		if awayLastFiveErr == nil && awayTeamLastFive != nil {
			if response["last_five_games"] == nil {
				response["last_five_games"] = gin.H{}
			}
			response["last_five_games"].(gin.H)["away_team"] = awayTeamLastFive
		}
	}

	c.JSON(http.StatusOK, response)
}

func (h *GameHandler) AddGameHighlight(c *gin.Context) {
	var req models.AddGameHighlightRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid request body: " + err.Error()})
		return
	}

	err := h.repo.AddGameHighlight(c.Request.Context(), req.GameID, req.HighlightLink)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, gin.H{"message": "Game highlight updated successfully"})
}

func (h *GameHandler) GetUpcomingLineup(c *gin.Context) {
	gameID, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid game id"})
		return
	}

	starters, err := h.repo.GetExpectedStarters(c.Request.Context(), gameID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, starters)
}

// GetGameTeamStats serves both teams' stats for one game. A game with nothing
// recorded yet is a 200 with both halves absent.
func (h *GameHandler) GetGameTeamStats(c *gin.Context) {
	gameID, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid game id"})
		return
	}

	stats, err := h.repo.GetGameTeamStats(c.Request.Context(), gameID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}
	if stats == nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "game not found"})
		return
	}

	c.JSON(http.StatusOK, stats)
}

func (h *GameHandler) GetPlayoffSeriesBySeason(c *gin.Context) {
	seasonID, err := strconv.Atoi(c.Param("season_id"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid season_id format"})
		return
	}

	series, err := h.repo.GetPlayoffSeriesBySeason(c.Request.Context(), seasonID)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, series)
}
