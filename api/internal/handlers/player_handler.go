package handlers

import (
	"log"
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"github.com/ryanmogauro/6man/api/internal/models"
)

type PlayerHandler struct {
	repo PlayerStore
}

func NewPlayerHandler(repo PlayerStore) *PlayerHandler {
	return &PlayerHandler{repo: repo}
}

func (h *PlayerHandler) ListPlayers(c *gin.Context) {
	limit, _ := strconv.Atoi(c.DefaultQuery("limit", "100"))
	search := c.Query("search")

	players, err := h.repo.List(limit, search)

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, players)
}

func (h *PlayerHandler) GetPlayer(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid id"})
		return
	}

	playerCh := make(chan *models.Player)
	playerErrCh := make(chan error)
	gamesCh := make(chan []models.PlayerLastFiveGames)
	gamesErrCh := make(chan error)
	awardsCh := make(chan []models.RawPlayerAward)
	awardsErrCh := make(chan error)
	currentTeamCh := make(chan *models.PlayerCurrentTeam)
	currentTeamErrCh := make(chan error)
	recentSeasonCh := make(chan *models.PlayerRecentSeason)
	recentSeasonErrCh := make(chan error)
	currentInjuryCh := make(chan *models.PlayerCurrentInjury)
	currentInjuryErrCh := make(chan error)

	go func() {
		player, err := h.repo.GetByID(id)
		playerCh <- player
		playerErrCh <- err
	}()
	go func() {
		games, err := h.repo.LastFiveGames(id)
		gamesCh <- games
		gamesErrCh <- err
	}()
	go func() {
		awards, err := h.repo.GetAwards(id)
		awardsCh <- awards
		awardsErrCh <- err
	}()
	go func() {
		currentTeam, err := h.repo.GetPlayerCurrentTeam(id)
		currentTeamCh <- currentTeam
		currentTeamErrCh <- err
	}()

	go func() {
		recentSeason, err := h.repo.GetPlayerRecentSeason(id)
		recentSeasonCh <- recentSeason
		recentSeasonErrCh <- err
	}()
	go func() {
		currentInjury, err := h.repo.GetPlayerCurrentInjury(id)
		currentInjuryCh <- currentInjury
		currentInjuryErrCh <- err
	}()

	player := <-playerCh
	playerErr := <-playerErrCh
	games := <-gamesCh
	gamesErr := <-gamesErrCh
	awards := <-awardsCh
	awardsErr := <-awardsErrCh
	currentTeam := <-currentTeamCh
	currentTeamErr := <-currentTeamErrCh
	recentSeason := <-recentSeasonCh
	recentSeasonErr := <-recentSeasonErrCh
	currentInjury := <-currentInjuryCh
	currentInjuryErr := <-currentInjuryErrCh

	if playerErr != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": playerErr.Error()})
		return
	}
	if gamesErr != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": gamesErr.Error()})
		return
	}
	if awardsErr != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": awardsErr.Error()})
		return
	}
	// A missing current team, season or injury is normal, so those are not fatal.
	if currentTeamErr != nil {
		log.Printf("Warning: Could not get current team for player %d: %v", id, currentTeamErr)
		currentTeam = nil
	}
	if recentSeasonErr != nil {
		log.Printf("Warning: Could not get recent season for player %d: %v", id, recentSeasonErr)
		recentSeason = nil
	}
	if currentInjuryErr != nil {
		log.Printf("Warning: Could not get current injury for player %d: %v", id, currentInjuryErr)
		currentInjury = nil
	}
	if player == nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "player not found"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"player":          player,
		"last_five_games": games,
		"awards":          awards,
		"current_team":    currentTeam,
		"recent_season":   recentSeason,
		"current_injury":  currentInjury,
	})
}

func (h *PlayerHandler) GetPlayerAwards(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)

	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid id"})
		return
	}

	awards, err := h.repo.GetAwards(id)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	awardMap := make(map[string]models.PlayerAward)

	for _, award := range awards {
		desc := award.AwardTitle
		if award.AwardTeamNumber != 0 {
			strNum := strconv.Itoa(int(award.AwardTeamNumber))
			desc += strNum
		}

		awardEntry, ok := awardMap[desc]

		if ok {
			awardEntry.Seasons = append(awardEntry.Seasons, award.Season)
			awardMap[desc] = awardEntry
		} else {
			awardMap[desc] = models.PlayerAward{
				AwardTitle: models.AwardDisplayNames[desc],
				Seasons:    []string{award.Season},
				Category:   models.AwardToCategory[desc],
			}
		}
	}

	formattedAwards := []models.PlayerAward{}

	for _, formattedAward := range awardMap {
		formattedAwards = append(formattedAwards, formattedAward)
	}

	c.JSON(http.StatusOK, formattedAwards)
}

func (h *PlayerHandler) GetPlayerSeason(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		log.Printf("[GetPlayerSeason] Error parsing player ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid player id"})
		return
	}

	season, err := strconv.Atoi(c.Param("season"))
	if err != nil {
		log.Printf("[GetPlayerSeason] Error parsing season: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid season"})
		return
	}

	gameLogsCh := make(chan []models.PlayerSeasonGameLog)
	gameLogsErrCh := make(chan error)
	statsCh := make(chan *models.PlayerSeasonStats)
	statsErrCh := make(chan error)
	awardsCh := make(chan []models.PlayerSeasonAward)
	awardsErrCh := make(chan error)

	go func() {
		logs, err := h.repo.GetAllSeasonGames(id, season)
		if err != nil {
			log.Printf("[GetPlayerSeason] Error in GetAllSeasonGames: %v", err)
		}
		gameLogsCh <- logs
		gameLogsErrCh <- err
	}()

	go func() {
		stats, err := h.repo.GetAllSeasonStats(id, season)
		if err != nil {
			log.Printf("[GetPlayerSeason] Error in GetAllSeasonStats: %v", err)
		}
		statsCh <- stats
		statsErrCh <- err
	}()

	go func() {
		awards, err := h.repo.GetPlayerSeasonAwards(id, season)
		if err != nil {
			log.Printf("[GetPlayerSeason] Error in GetPlayerSeasonAwards: %v", err)
		}
		awardsCh <- awards
		awardsErrCh <- err
	}()

	gameLogs := <-gameLogsCh
	gameLogsErr := <-gameLogsErrCh
	stats := <-statsCh
	statsErr := <-statsErrCh
	awards := <-awardsCh
	awardsErr := <-awardsErrCh

	if gameLogsErr != nil {
		log.Printf("[GetPlayerSeason] Game logs error for player %d: %v", id, gameLogsErr)
		c.JSON(http.StatusInternalServerError, gin.H{"error": gameLogsErr.Error()})
		return
	}

	if statsErr != nil {
		log.Printf("[GetPlayerSeason] Season stats error for player %d: %v", id, statsErr)
		c.JSON(http.StatusInternalServerError, gin.H{"error": statsErr.Error()})
		return
	}

	if awardsErr != nil {
		log.Printf("[GetPlayerSeason] Season awards error for player %d: %v", id, awardsErr)
		c.JSON(http.StatusInternalServerError, gin.H{"error": awardsErr.Error()})
		return
	}

	if awards == nil {
		awards = []models.PlayerSeasonAward{}
	}

	c.JSON(http.StatusOK, gin.H{
		"game_logs_by_season": gameLogs,
		"stats":               stats,
		"awards":              awards,
	})
}

func (h *PlayerHandler) GetPlayerInjuries(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)

	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid id"})
		return
	}

	injuries, err := h.repo.GetPlayerInjuries(id)

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Server error"})
		return
	}

	if injuries == nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "team not found"})
		return
	}

	c.JSON(http.StatusOK, injuries)

}

func (h *PlayerHandler) GetPlayerMovement(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)

	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid id"})
		return
	}

	movement, err := h.repo.GetPlayerMovements(id)

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Server error"})
	}

	if movement == nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "player movementnot found"})
	}

	c.JSON(http.StatusOK, movement)
}

func (h *PlayerHandler) GetPlayerTrades(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)

	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid id"})
		return
	}

	trades, err := h.repo.GetPlayerTrades(id)

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Server error"})
	}

	if trades == nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "player movementnot found"})
	}

	c.JSON(http.StatusOK, trades)
}

func (h *PlayerHandler) GetPlayerMovementDetailed(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)

	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid id"})
		return
	}

	movements, err := h.repo.GetPlayerMovements(id)

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Server error"})
	}

	trades, err := h.repo.GetPlayerTrades(id)

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Server error"})
	}

	c.JSON(http.StatusOK, gin.H{
		"movements": movements,
		"trades":    trades,
	})
}

func (h *PlayerHandler) GetPlayerSeasonOverview(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		log.Printf("[GetPlayerSeasonOverview] Error parsing player ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid player id"})
		return
	}

	overview, err := h.repo.GetPlayerSeasonOverview(id)
	if err != nil {
		log.Printf("[GetPlayerSeasonOverview] Error getting player season overview: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	if overview == nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "player not found or no season data available"})
		return
	}

	c.JSON(http.StatusOK, overview)
}

func (h *PlayerHandler) GetPlayerGameLog(c *gin.Context) {
	playerID, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		log.Printf("[GetPlayerGameLog] Error parsing player ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid player id"})
		return
	}

	gameID, err := strconv.ParseInt(c.Param("game_id"), 10, 64)
	if err != nil {
		log.Printf("[GetPlayerGameLog] Error parsing game ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid game id"})
		return
	}

	gameLogCh := make(chan *models.PlayerGameLog)
	gameLogErrCh := make(chan error)
	shotsCh := make(chan []models.PlayerGameShotChart)
	shotsErrCh := make(chan error)

	go func() {
		gameLog, err := h.repo.GetPlayerGameLog(playerID, gameID)
		gameLogCh <- gameLog
		gameLogErrCh <- err
	}()

	go func() {
		shots, err := h.repo.GetPlayerShotChartByGame(playerID, gameID)
		shotsCh <- shots
		shotsErrCh <- err
	}()

	gameLog := <-gameLogCh
	gameLogErr := <-gameLogErrCh
	shots := <-shotsCh
	shotsErr := <-shotsErrCh

	if gameLogErr != nil {
		log.Printf("[GetPlayerGameLog] Error getting player game log: %v", gameLogErr)
		c.JSON(http.StatusInternalServerError, gin.H{"error": gameLogErr.Error()})
		return
	}

	if gameLog == nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "game log not found"})
		return
	}

	// Shot chart data does not exist for every game.
	if shotsErr != nil {
		log.Printf("[GetPlayerGameLog] Warning: Could not get shot chart for player %d in game %d: %v", playerID, gameID, shotsErr)
		shots = []models.PlayerGameShotChart{}
	}

	c.JSON(http.StatusOK, gin.H{
		"game_log": gameLog,
		"shots":    shots,
	})
}

func (h *PlayerHandler) GetPlayerCareerHighs(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		log.Printf("[GetPlayerCareerHighs] Error parsing player ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid player id"})
		return
	}

	careerHighs, err := h.repo.GetPlayerCareerHighs(id)
	if err != nil {
		log.Printf("[GetPlayerCareerHighs] Error getting career highs: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	if careerHighs == nil || len(careerHighs) == 0 {
		c.JSON(http.StatusNotFound, gin.H{"error": "no career highs found for player"})
		return
	}

	c.JSON(http.StatusOK, careerHighs)
}

func (h *PlayerHandler) GetPlayerTopPerformances(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		log.Printf("[GetPlayerTopPerformances] Error parsing player ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid player id"})
		return
	}

	performances, err := h.repo.GetPlayerTopPerformances(id)
	if err != nil {
		log.Printf("[GetPlayerTopPerformances] Error getting top performances: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	if performances == nil || len(performances) == 0 {
		c.JSON(http.StatusNotFound, gin.H{"error": "no performances found for player"})
		return
	}

	c.JSON(http.StatusOK, performances)
}

func (h *PlayerHandler) GetPlayerTopSeasons(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		log.Printf("[GetPlayerTopSeasons] Error parsing player ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid player id"})
		return
	}

	topSeasons, err := h.repo.GetPlayerTopSeasons(id)
	if err != nil {
		log.Printf("[GetPlayerTopSeasons] Error getting top seasons: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	if topSeasons == nil || len(topSeasons) == 0 {
		c.JSON(http.StatusNotFound, gin.H{"error": "no seasons found for player"})
		return
	}

	c.JSON(http.StatusOK, topSeasons)
}

func (h *PlayerHandler) GetPlayerCareerTotals(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		log.Printf("[GetPlayerCareerTotals] Error parsing player ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid player id"})
		return
	}

	careerTotals, err := h.repo.GetPlayerCareerTotals(id)
	if err != nil {
		log.Printf("[GetPlayerCareerTotals] Error getting career totals: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	if careerTotals == nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "no career totals found for player"})
		return
	}

	c.JSON(http.StatusOK, careerTotals)
}

func (h *PlayerHandler) GetPlayerCareerStats(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)

	if err != nil {
		log.Printf("[GetPlayerCareerStats] Error parsing player ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid player id"})
		return
	}

	careerTotalsCh := make(chan *models.PlayerCareerTotals)
	careerTotalsErrCh := make(chan error)
	careerHighsCh := make(chan []models.PlayerCareerHigh)
	careerHighsErrCh := make(chan error)
	topPerformancesCh := make(chan []models.PlayerTopPerformance)
	topPerformancesErrCh := make(chan error)
	topSeasonsCh := make(chan []models.PlayerTopSeason)
	topSeasonsErrCh := make(chan error)

	go func() {
		careerTotals, err := h.repo.GetPlayerCareerTotals(id)
		careerTotalsCh <- careerTotals
		careerTotalsErrCh <- err
	}()

	go func() {
		careerHighs, err := h.repo.GetPlayerCareerHighs(id)
		careerHighsCh <- careerHighs
		careerHighsErrCh <- err
	}()

	go func() {
		topPerformances, err := h.repo.GetPlayerTopPerformances(id)
		topPerformancesCh <- topPerformances
		topPerformancesErrCh <- err
	}()

	go func() {
		topSeasons, err := h.repo.GetPlayerTopSeasons(id)
		topSeasonsCh <- topSeasons
		topSeasonsErrCh <- err
	}()

	careerTotals := <-careerTotalsCh
	careerTotalsErr := <-careerTotalsErrCh
	careerHighs := <-careerHighsCh
	careerHighsErr := <-careerHighsErrCh
	topPerformances := <-topPerformancesCh
	topPerformancesErr := <-topPerformancesErrCh
	topSeasons := <-topSeasonsCh
	topSeasonsErr := <-topSeasonsErrCh

	if careerTotalsErr != nil {
		log.Printf("[GetPlayerCareerStats] Career totals error for player %d: %v", id, careerTotalsErr)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get career totals: " + careerTotalsErr.Error()})
		return
	}

	if careerHighsErr != nil {
		log.Printf("[GetPlayerCareerStats] Career highs error for player %d: %v", id, careerHighsErr)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get career highs: " + careerHighsErr.Error()})
		return
	}

	if topPerformancesErr != nil {
		log.Printf("[GetPlayerCareerStats] Top performances error for player %d: %v", id, topPerformancesErr)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get top performances: " + topPerformancesErr.Error()})
		return
	}

	if topSeasonsErr != nil {
		log.Printf("[GetPlayerCareerStats] Top seasons error for player %d: %v", id, topSeasonsErr)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to get top seasons: " + topSeasonsErr.Error()})
		return
	}

	if careerTotals == nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "no career data found for player"})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"career_totals":    careerTotals,
		"career_highs":     careerHighs,
		"top_performances": topPerformances,
		"top_seasons":      topSeasons,
	})
}

func (h *PlayerHandler) GetPlayerDisciplinary(c *gin.Context) {
	id, err := strconv.ParseInt(c.Param("id"), 10, 64)
	if err != nil {
		log.Printf("[GetPlayerDisciplinary] Error parsing player ID: %v", err)
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid player id"})
		return
	}

	disciplinaryRecords, err := h.repo.GetPlayerDisciplinary(id)
	if err != nil {
		log.Printf("[GetPlayerDisciplinary] Error getting disciplinary records: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	if disciplinaryRecords == nil || len(disciplinaryRecords) == 0 {
		c.JSON(http.StatusOK, []models.PlayerDisciplinary{})
		return
	}

	c.JSON(http.StatusOK, disciplinaryRecords)
}

func (h *PlayerHandler) SearchPlayers(c *gin.Context) {
	query := c.Query("query")
	if query == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "query parameter is required"})
		return
	}

	limit := 50
	if limitStr := c.Query("limit"); limitStr != "" {
		if parsedLimit, err := strconv.Atoi(limitStr); err == nil && parsedLimit > 0 && parsedLimit <= 100 {
			limit = parsedLimit
		}
	}

	players, err := h.repo.List(limit, query)
	if err != nil {
		log.Printf("[SearchPlayers] Error searching for players: %v", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, players)
}
