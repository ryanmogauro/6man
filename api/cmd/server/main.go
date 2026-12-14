package main

import (
	"context"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/joho/godotenv"
	"github.com/ryanmogauro/6man/api/internal/espn"
	"github.com/ryanmogauro/6man/api/internal/handlers"
	"github.com/ryanmogauro/6man/api/internal/live"
	"github.com/ryanmogauro/6man/api/internal/reddit"
	"github.com/ryanmogauro/6man/api/internal/repository"
	"github.com/ryanmogauro/6man/api/pkg/postgres"
	sp "github.com/ryanmogauro/6man/api/pkg/supabase"
)

func main() {
	if err := godotenv.Load(); err != nil {
		log.Println("no .env file found, using environment variables")
	}

	supabaseClient, err := sp.New()
	if err != nil {
		log.Fatalf("failed to create supabase client: %v", err)
	}

	dbConfig, err := postgres.FromEnv()
	if err != nil {
		log.Fatalf("failed to read database configuration: %v", err)
	}
	db, err := postgres.Open(dbConfig)
	if err != nil {
		log.Fatalf("failed to connect to database: %v", err)
	}
	defer db.Close()

	// Live infrastructure. Every background goroutine stops when ctx is cancelled.

	ctx, stopSignals := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stopSignals()

	// ID mappings are read-only after load.
	mappingsBucket := os.Getenv("MAPPINGS_BUCKET")
	if mappingsBucket == "" {
		mappingsBucket = "bird-app-configs"
	}

	log.Println("loading ID mappings from S3...")
	idMappings, err := live.LoadMappingsFromS3(ctx, mappingsBucket)
	if err != nil {
		log.Fatalf("failed to load ID mappings: %v", err)
	}
	log.Println("ID mappings loaded successfully")

	dbWriter := live.NewDBWriter(db, 100)
	go dbWriter.Run(ctx)

	sfnARN := os.Getenv("STEP_FUNCTION_ARN")
	var sfnClient *live.StepFunctionsClient
	if sfnARN != "" {
		sfnClient, err = live.NewStepFunctionsClient(ctx, sfnARN)
		if err != nil {
			// Non-fatal: the Hub skips finalization when sfnClient is nil.
			log.Printf("warning: failed to create Step Functions client: %v", err)
		}
	} else {
		log.Println("warning: STEP_FUNCTION_ARN not set, game finalization will not be triggered")
	}

	// Run is started after the initial seed, which writes Hub state directly.
	hub := live.NewHub(dbWriter, sfnClient)

	gameRepo := repository.NewGameRepository(supabaseClient, db)

	seedHub := func(ctx context.Context, date time.Time) error {
		games, err := gameRepo.ListByDateWithTeams(ctx, date)
		if err != nil {
			return err
		}
		dateStr := date.UTC().Format("2006-01-02")
		summaries := make([]live.GameSummary, 0, len(games))
		for _, g := range games {
			summaries = append(summaries, live.GameSummary{
				GameID:               int(g.GameID),
				SeasonID:             g.SeasonID,
				SeasonType:           g.SeasonType,
				GameDate:             g.GameDate.UTC().Format(time.RFC3339),
				HomeTeamID:           int(g.HomeTeamID),
				AwayTeamID:           int(g.AwayTeamID),
				Network:              g.Network,
				HomeScore:            g.HomeScore,
				AwayScore:            g.AwayScore,
				Period:               g.Period,
				Clock:                g.Clock,
				Status:               live.GameStatus(g.Status),
				UpdatedAt:            g.UpdatedAt.UTC().Format(time.RFC3339),
				HomeTeamAbbreviation: g.HomeTeamAbbreviation,
				AwayTeamAbbreviation: g.AwayTeamAbbreviation,
				HomeTeamNickname:     g.HomeTeamNickname,
				AwayTeamNickname:     g.AwayTeamNickname,
				HomeTeamRecord:       g.HomeTeamRecord,
				AwayTeamRecord:       g.AwayTeamRecord,
			})
		}
		hub.Reseed(summaries, dateStr)
		return nil
	}

	// Seed directly: Run has not started, so nothing consumes the reseed channel yet.
	{
		gameDate := live.CurrentGameDate()
		games, err := gameRepo.ListByDateWithTeams(ctx, gameDate)
		if err != nil {
			log.Printf("warning: initial hub seed failed: %v", err)
		} else {
			dateStr := gameDate.Format("2006-01-02")
			summaries := make([]live.GameSummary, 0, len(games))
			for _, g := range games {
				summaries = append(summaries, live.GameSummary{
					GameID:               int(g.GameID),
					SeasonID:             g.SeasonID,
					SeasonType:           g.SeasonType,
					GameDate:             g.GameDate.UTC().Format(time.RFC3339),
					HomeTeamID:           int(g.HomeTeamID),
					AwayTeamID:           int(g.AwayTeamID),
					Network:              g.Network,
					HomeScore:            g.HomeScore,
					AwayScore:            g.AwayScore,
					Period:               g.Period,
					Clock:                g.Clock,
					Status:               live.GameStatus(g.Status),
					UpdatedAt:            g.UpdatedAt.UTC().Format(time.RFC3339),
					HomeTeamAbbreviation: g.HomeTeamAbbreviation,
					AwayTeamAbbreviation: g.AwayTeamAbbreviation,
					HomeTeamNickname:     g.HomeTeamNickname,
					AwayTeamNickname:     g.AwayTeamNickname,
					HomeTeamRecord:       g.HomeTeamRecord,
					AwayTeamRecord:       g.AwayTeamRecord,
				})
			}
			hub.SeedGames(summaries, dateStr)
		}
	}

	go hub.Run(ctx)

	seeder := live.NewSeeder(seedHub)
	go seeder.Run(ctx)

	bdlAPIKey := os.Getenv("BDL_API_KEY")
	if bdlAPIKey == "" {
		log.Println("warning: BDL_API_KEY not set, live game polling will not work")
	}

	gamePoller := live.NewGamePoller(bdlAPIKey, idMappings, hub)
	go gamePoller.Run(ctx)

	oddsPoller := live.NewOddsPoller(bdlAPIKey, hub)
	go oddsPoller.Run(ctx)

	log.Println("live infrastructure started (hub, game poller, odds poller, db writer)")

	playerRepo := repository.NewPlayerRepository(supabaseClient, db)
	teamRepo := repository.NewTeamRepository(supabaseClient, db)

	newsRepo := repository.NewNewsRepository(supabaseClient)
	statsRepo := repository.NewStatsRepository(supabaseClient, db)

	// Without credentials /news/reddit reports 503; other routes are unaffected.
	var redditClient handlers.RedditClient
	if cfg, err := reddit.ConfigFromEnv(); err != nil {
		log.Printf("warning: reddit integration disabled: %v", err)
	} else if rc, err := reddit.New(cfg); err != nil {
		log.Printf("warning: reddit integration disabled: %v", err)
	} else {
		redditClient = rc
		log.Println("reddit client configured")
	}

	playerHandler := handlers.NewPlayerHandler(playerRepo)
	teamHandler := handlers.NewTeamHandler(teamRepo)
	gameHandler := handlers.NewGameHandler(gameRepo, teamRepo)
	newsHandler := handlers.NewNewsHandler(newsRepo, espn.NewClient(), redditClient)
	statsHandler := handlers.NewStatsHandler(statsRepo)

	wsHandler := handlers.NewWSHandler(hub)

	// Guards the routes that write. An unset key rejects all writes.
	writeKey := os.Getenv("API_WRITE_KEY")
	if writeKey == "" {
		log.Println("API_WRITE_KEY is not set: POST /games/:id/highlights and POST /news/articles will reject every request")
	}
	requireWriteKey := handlers.RequireWriteKey(writeKey)

	router := gin.Default()

	router.GET("/healthz", func(c *gin.Context) { c.JSON(200, gin.H{"status": "ok"}) })

	router.GET("/players", playerHandler.ListPlayers)
	router.GET("/players/search", playerHandler.SearchPlayers)
	router.GET("/players/:id", playerHandler.GetPlayer)
	router.GET("/players/:id/awards", playerHandler.GetPlayerAwards)
	router.GET("/players/:id/seasons", playerHandler.GetPlayerSeasonOverview)
	router.GET("/players/:id/seasons/:season", playerHandler.GetPlayerSeason)
	router.GET("/players/:id/seasons/:season/game-logs", gameHandler.GetPlayerGameLogsBySeason)
	router.GET("/players/:id/games/:game_id", playerHandler.GetPlayerGameLog)
	router.GET("/players/:id/career/highs", playerHandler.GetPlayerCareerHighs)
	router.GET("/players/:id/career/totals", playerHandler.GetPlayerCareerTotals)
	router.GET("/players/:id/career/stats", playerHandler.GetPlayerCareerStats)
	router.GET("/players/:id/career/top-performances", playerHandler.GetPlayerTopPerformances)
	router.GET("/players/:id/injuries", playerHandler.GetPlayerInjuries)
	router.GET("/players/:id/disciplinary", playerHandler.GetPlayerDisciplinary)
	router.GET("/players/:id/transactions", playerHandler.GetPlayerMovementDetailed)
	router.GET("/players/:id/transactions/trades", playerHandler.GetPlayerTrades)
	router.GET("/players/:id/transactions/movement", playerHandler.GetPlayerMovement)

	router.GET("/teams", teamHandler.ListTeams)
	router.GET("/teams/:id", teamHandler.GetTeamOverView)
	router.GET("/teams/:id/roster/:season", teamHandler.GetTeamRoster)
	router.GET("/teams/:id/retired-jerseys", teamHandler.GetRetiredJerseys)
	router.GET("/teams/:id/games/:season", teamHandler.GetTeamSeasonGames)
	router.GET("/teams/:id/draft-history", teamHandler.GetTeamDraftHistory)
	router.GET("/teams/:id/history", teamHandler.GetTeamHistory)

	router.GET("/draft/:season", teamHandler.GetDraftPicksBySeason)

	router.GET("/games", gameHandler.ListGames)
	router.GET("/games/:id", gameHandler.GetGame)
	// A read despite being a POST, so no write key.
	router.POST("/games/:id/detailed", gameHandler.GetDetailedGamesByID)
	router.GET("/games/:id/upcoming-lineup", gameHandler.GetUpcomingLineup)
	router.GET("/games/:id/team-stats", gameHandler.GetGameTeamStats)
	router.GET("/games/playoffs/:season_id", gameHandler.GetPlayoffSeriesBySeason)
	router.GET("/games/top-performances/:date", gameHandler.GetTopPerforancesByDate)
	router.POST("/games/:id/highlights", requireWriteKey, gameHandler.AddGameHighlight)

	// WebSockets
	router.GET("/ws/games", wsHandler.HandleGames)
	router.GET("/ws/games/:id", wsHandler.HandleGame)

	router.GET("/stats/leaders/:year", statsHandler.GetStatLeadersByYear)
	router.GET("/stats/leaders/:year/ppg", statsHandler.GetTopPPG)
	router.GET("/stats/leaders/:year/apg", statsHandler.GetTopAPG)
	router.GET("/stats/leaders/:year/rpg", statsHandler.GetTopRPG)
	router.GET("/stats/leaders/:year/spg", statsHandler.GetTopSPG)
	router.GET("/stats/leaders/:year/bpg", statsHandler.GetTopBPG)
	router.GET("/stats/leaders/:year/topg", statsHandler.GetTopTOPG)
	router.GET("/stats/leaders/:year/fgapg", statsHandler.GetTopFGAPG)
	router.GET("/stats/leaders/:year/3fgapg", statsHandler.GetTop3FGAPG)
	router.GET("/stats/leaders/:year/fgp", statsHandler.GetTopFGP)
	router.GET("/stats/leaders/:year/ftapg", statsHandler.GetTopFTA)

	router.GET("/stats/teams/leaders/:year", statsHandler.GetTeamStatLeadersByYear)
	router.GET("/stats/teams/leaders/:year/:stat", statsHandler.GetTeamStatRankings)

	router.GET("/standings/season/:seasonId", teamHandler.GetStandingsBySeasonID)
	router.GET("/standings/league/:seasonId", teamHandler.GetLeagueStandings)

	router.GET("/news/reddit", newsHandler.GetTopNBA)
	router.GET("/news/articles", newsHandler.GetESPNArticles)
	router.POST("/news/articles", requireWriteKey, newsHandler.AddNewsArticle)

	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}

	// Serve through http.Server so a deploy can drain in-flight requests.
	srv := &http.Server{
		Addr:    ":" + port,
		Handler: router,
	}

	go func() {
		log.Printf("server listening on :%s", port)
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Fatalf("http server: %v", err)
		}
	}()

	<-ctx.Done()
	stopSignals()
	log.Println("shutdown requested, draining connections")

	// Stays within the ECS task's 30s stopTimeout. Shutdown does not wait for
	// hijacked connections; WebSocket clients reconnect to the new task.
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()

	if err := srv.Shutdown(shutdownCtx); err != nil {
		log.Printf("graceful shutdown did not finish: %v", err)
	}
	log.Println("server stopped")
}
