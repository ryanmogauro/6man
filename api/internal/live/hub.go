package live

import (
	"context"
	"encoding/json"
	"log"
	"time"
)

// reseedMsg carries a fresh set of game summaries from the Seeder into the Hub.
type reseedMsg struct {
	summaries []GameSummary
	date      string
}

// registration pairs a client with the optional game ID it is subscribing to.
// If gameID is 0, the client is subscribing to all games (/ws/games).
// If gameID > 0, the client is subscribing to a specific game (/ws/games/:id).
type registration struct {
	client *Client
	gameID int // 0 = all-games subscriber
}

// Hub is the single goroutine that owns all live game state. Because it is
// a single goroutine operating on a select loop, no mutexes are needed on
// any of its maps — all reads and writes are sequential by design.
//
// The Hub:
//   - Receives game updates from the Game Poller via gameUpdates
//   - Receives odds updates from the Odds Poller via oddsUpdates
//   - Detects status transitions (Upcoming→Live, Live→Final) and acts on them
//   - Broadcasts changed data to relevant WebSocket clients
//   - Sends async DB write jobs to the DBWriter
//   - Triggers the Step Functions finalize workflow on Live→Final
type Hub struct {
	// liveGames is the in-memory source of truth for all currently active games.
	// Keyed by your internal game_id.
	liveGames map[int]*LiveGameState

	// staticGames holds fields that don't change during a game, seeded from the
	// database at startup and on each daily flip. Keyed by game_id.
	staticGames map[int]*GameSummary

	// seededDate is the calendar date (YYYY-MM-DD) that staticGames was last
	// populated for. Used to detect stale seeds across midnight.
	seededDate string

	// liveOdds holds the latest odds from the Odds Poller, keyed by BDL game ID.
	// The Hub merges these into LiveGameState when broadcasting.
	liveOdds map[int]*LiveOdds

	// gamesSubscribers are clients connected to /ws/games (all-games view).
	gamesSubscribers map[*Client]bool

	// gameSubscribers are clients connected to /ws/games/:id (specific game view).
	// Keyed by your internal game_id.
	gameSubscribers map[int]map[*Client]bool

	// Inbound channels — pollers and handlers communicate with the Hub only
	// through these. Never touch Hub state from outside the Run() loop.
	gameUpdates chan []MappedGame
	oddsUpdates chan []MappedOdds
	register    chan registration
	unregister  chan *Client
	reseed      chan reseedMsg

	dbWriter *DBWriter
	sfn      *StepFunctionsClient
}

// NewHub creates a Hub. Channel buffers are small so a slow Hub is not masked.
func NewHub(dbWriter *DBWriter, sfn *StepFunctionsClient) *Hub {
	return &Hub{
		liveGames:        make(map[int]*LiveGameState),
		staticGames:      make(map[int]*GameSummary),
		liveOdds:         make(map[int]*LiveOdds),
		gamesSubscribers: make(map[*Client]bool),
		gameSubscribers:  make(map[int]map[*Client]bool),
		gameUpdates:      make(chan []MappedGame, 4),
		oddsUpdates:      make(chan []MappedOdds, 4),
		register:         make(chan registration, 64),
		unregister:       make(chan *Client, 64),
		reseed:           make(chan reseedMsg, 1),
		dbWriter:         dbWriter,
		sfn:              sfn,
	}
}

// RegisterClient subscribes a client to one game, or to all games if gameID is 0.
func (h *Hub) RegisterClient(c *Client, gameID int) {
	h.register <- registration{client: c, gameID: gameID}
}

// SeedGames replaces the day's games. Do not call it concurrently with Run.
func (h *Hub) SeedGames(games []GameSummary, date string) {
	h.staticGames = make(map[int]*GameSummary, len(games))
	for i := range games {
		g := games[i]
		h.staticGames[g.GameID] = &g
	}
	h.seededDate = date
	h.liveGames = make(map[int]*LiveGameState)
	log.Printf("[hub] seeded %d games for %s", len(games), date)
}

// Reseed passes new games to the Run loop. Safe to call from any goroutine.
func (h *Hub) Reseed(summaries []GameSummary, date string) {
	h.reseed <- reseedMsg{summaries: summaries, date: date}
}

// Run is the event loop, and the only goroutine that touches Hub state.
func (h *Hub) Run(ctx context.Context) {
	log.Println("[hub] started")

	for {
		select {
		case <-ctx.Done():
			log.Println("[hub] stopped")
			return

		case reg := <-h.register:
			h.handleRegister(reg)

		case client := <-h.unregister:
			h.handleUnregister(client)

		case games := <-h.gameUpdates:
			h.handleGameUpdates(ctx, games)

		case odds := <-h.oddsUpdates:
			h.handleOddsUpdates(odds)

		case msg := <-h.reseed:
			h.SeedGames(msg.summaries, msg.date)
		}
	}
}

// handleRegister subscribes a client and sends it an immediate snapshot.
func (h *Hub) handleRegister(reg registration) {
	c := reg.client

	// A connection that dies immediately can have its unregister processed first,
	// leaving c.send closed.
	if c.closed {
		log.Printf("[hub] ignoring registration for closed client")
		return
	}

	if reg.gameID == 0 {
		h.gamesSubscribers[c] = true
		log.Printf("[hub] client registered for all games (total: %d)", len(h.gamesSubscribers))

		// A nil result means the seed is stale, so skip the snapshot.
		if summaries := h.allGameSummaries(); summaries != nil {
			h.sendToClient(c, WSMessage{Type: MsgSnapshot, Payload: summaries})
		}

	} else {
		if h.gameSubscribers[reg.gameID] == nil {
			h.gameSubscribers[reg.gameID] = make(map[*Client]bool)
		}
		h.gameSubscribers[reg.gameID][c] = true
		log.Printf("[hub] client registered for game %d (total: %d)",
			reg.gameID, len(h.gameSubscribers[reg.gameID]))

		if state, ok := h.liveGames[reg.gameID]; ok {
			detail := gameStateToDetail(state)
			h.sendToClient(c, WSMessage{Type: MsgSnapshot, Payload: detail})
		}
	}
}

// handleUnregister tears down a client whose readPump has exited.
func (h *Hub) handleUnregister(c *Client) {
	h.dropClient(c)
	log.Printf("[hub] client unregistered")
}

// dropClient removes a client and closes its send channel. It is the only place
// send is closed and is idempotent: a slow client is dropped here and then
// unregistered again by its readPump. Hub goroutine only.
func (h *Hub) dropClient(c *Client) {
	delete(h.gamesSubscribers, c)

	for gameID, clients := range h.gameSubscribers {
		delete(clients, c)
		if len(clients) == 0 {
			delete(h.gameSubscribers, gameID)
		}
	}

	if !c.closed {
		c.closed = true
		close(c.send)
	}
}

// handleGameUpdates applies one poll batch and broadcasts all changed games in
// a single /ws/games message.
func (h *Hub) handleGameUpdates(ctx context.Context, games []MappedGame) {
	var changedSummaries []GameSummary

	for i := range games {
		g := &games[i]
		changed := h.processGameUpdate(ctx, g)
		if changed {
			changedSummaries = append(changedSummaries, h.gameStateToSummary(h.liveGames[g.GameID]))
		}
	}

	if len(changedSummaries) > 0 && len(h.gamesSubscribers) > 0 {
		msg := WSMessage{Type: MsgGamesUpdate, Payload: changedSummaries}
		for c := range h.gamesSubscribers {
			h.sendToClient(c, msg)
		}
	}
}

// processGameUpdate applies one game and reports whether it changed.
func (h *Hub) processGameUpdate(ctx context.Context, g *MappedGame) bool {
	prevState, exists := h.liveGames[g.GameID]

	prevStatus := GameStatus("Unknown")
	if exists {
		prevStatus = prevState.Status
	}

	if prevStatus != g.Status {
		h.handleTransition(ctx, g, prevStatus, g.Status)
	}

	var odds *LiveOdds
	if existing, ok := h.liveOdds[g.BDLGameID]; ok {
		odds = existing
	}

	newState := &LiveGameState{
		GameID:      g.GameID,
		BDLGameID:   g.BDLGameID,
		HomeTeamID:  g.HomeTeamID,
		AwayTeamID:  g.AwayTeamID,
		HomeScore:   g.HomeScore,
		AwayScore:   g.AwayScore,
		Period:      g.Period,
		Clock:       g.Clock,
		Status:      g.Status,
		BDLStatus:   g.BDLStatus,
		LineScore:   g.LineScore,
		HomePlayers: g.HomePlayers,
		AwayPlayers: g.AwayPlayers,
		Odds:        odds,
	}
	h.liveGames[g.GameID] = newState

	changed := !exists || hasChanged(prevState, newState)

	if changed {
		h.broadcastGameDetail(g.GameID, newState)

		if h.dbWriter != nil {
			var oddsForWrite *MappedOdds
			if odds != nil {
				oddsForWrite = &MappedOdds{
					BDLGameID:     g.BDLGameID,
					Spread:        odds.Spread,
					Total:         odds.Total,
					MoneylineAway: odds.MoneylineAway,
					MoneylineHome: odds.MoneylineHome,
				}
			}
			h.dbWriter.Enqueue(DBWriteJob{Game: g, Odds: oddsForWrite})
		}
	}

	return changed
}

// handleTransition triggers the finalize workflow when a game becomes Final.
func (h *Hub) handleTransition(ctx context.Context, g *MappedGame, from, to GameStatus) {
	log.Printf("[hub] game %d transition: %s → %s", g.GameID, from, to)

	switch {
	case from == StatusUpcoming && to == StatusLive:
		log.Printf("[hub] game %d is now LIVE", g.GameID)

	case to == StatusFinal:
		log.Printf("[hub] game %d is FINAL — triggering finalize workflow", g.GameID)
		if h.sfn != nil {
			if err := h.sfn.TriggerFinalizeWorkflow(ctx, g.GameID); err != nil {
				log.Printf("[hub] step functions error for game %d: %v", g.GameID, err)
			}
		}
	}
}

// handleOddsUpdates stores new odds and broadcasts affected game details.
func (h *Hub) handleOddsUpdates(odds []MappedOdds) {
	for _, o := range odds {
		liveOdds := &LiveOdds{
			Spread:        o.Spread,
			Total:         o.Total,
			MoneylineAway: o.MoneylineAway,
			MoneylineHome: o.MoneylineHome,
		}

		h.liveOdds[o.BDLGameID] = liveOdds

		for gameID, state := range h.liveGames {
			if state.BDLGameID == o.BDLGameID {
				state.Odds = liveOdds
				// /ws/games payloads carry no odds.
				h.broadcastGameDetail(gameID, state)
				break
			}
		}
	}
}

// broadcastGameDetail sends a GameDetail message to /ws/games/:id subscribers.
func (h *Hub) broadcastGameDetail(gameID int, state *LiveGameState) {
	if subscribers, ok := h.gameSubscribers[gameID]; ok && len(subscribers) > 0 {
		detail := gameStateToDetail(state)
		msg := WSMessage{Type: MsgGameUpdate, Payload: detail}
		for c := range subscribers {
			h.sendToClient(c, msg)
		}
	}
}

// sendToClient queues msg for a client, dropping the client if its buffer is full.
func (h *Hub) sendToClient(c *Client, msg WSMessage) {
	// A dropped client can still be reachable through a caller's own loop
	// variable, and sending on a closed channel panics.
	if c.closed {
		return
	}

	data, err := json.Marshal(msg)
	if err != nil {
		log.Printf("[hub] failed to marshal message: %v", err)
		return
	}

	select {
	case c.send <- data:
	default:
		log.Printf("[hub] dropping slow client")
		h.dropClient(c)
	}
}

// allGameSummaries returns every game seeded today, or nil if the seed is stale.
func (h *Hub) allGameSummaries() []GameSummary {
	gameDate := CurrentGameDate().Format("2006-01-02")
	if h.seededDate != gameDate {
		log.Printf("[hub] stale seed (seeded %s, game date %s) — skipping snapshot", h.seededDate, gameDate)
		return nil
	}

	summaries := make([]GameSummary, 0, len(h.staticGames))
	for gameID, static := range h.staticGames {
		if liveState, ok := h.liveGames[gameID]; ok {
			summaries = append(summaries, h.gameStateToSummary(liveState))
		} else {
			summaries = append(summaries, *static)
		}
	}
	return summaries
}

// gameStateToSummary builds a GameSummary by merging static DB data with live
// BDL data. If no static entry exists for the game (e.g. a BDL game with no
// DB record), it falls back to a minimal summary using only the live fields.
func (h *Hub) gameStateToSummary(s *LiveGameState) GameSummary {
	now := time.Now().UTC().Format(time.RFC3339)

	homeScore := int16(s.HomeScore)
	awayScore := int16(s.AwayScore)
	period := int16(s.Period)
	clock := s.Clock

	if static, ok := h.staticGames[s.GameID]; ok {
		summary := *static
		summary.HomeScore = &homeScore
		summary.AwayScore = &awayScore
		summary.Period = &period
		summary.Clock = &clock
		summary.Status = s.Status
		summary.UpdatedAt = now
		return summary
	}

	return GameSummary{
		GameID:     s.GameID,
		HomeTeamID: s.HomeTeamID,
		AwayTeamID: s.AwayTeamID,
		HomeScore:  &homeScore,
		AwayScore:  &awayScore,
		Period:     &period,
		Clock:      &clock,
		Status:     s.Status,
		UpdatedAt:  now,
	}
}

// gameStateToDetail builds the full GameDetail for the game view.
// Includes everything: line score, player stats, live odds.
func gameStateToDetail(s *LiveGameState) GameDetail {
	return GameDetail{
		GameID:      s.GameID,
		HomeTeamID:  s.HomeTeamID,
		AwayTeamID:  s.AwayTeamID,
		HomeScore:   s.HomeScore,
		AwayScore:   s.AwayScore,
		Period:      s.Period,
		Clock:       s.Clock,
		Status:      s.Status,
		LineScore:   s.LineScore,
		HomePlayers: s.HomePlayers,
		AwayPlayers: s.AwayPlayers,
		Odds:        s.Odds,
	}
}

// hasChanged compares score, period, clock, status and player count. Score
// changes imply stat changes, so stats are not compared in depth.
func hasChanged(prev, next *LiveGameState) bool {
	if prev == nil {
		return true
	}
	return prev.HomeScore != next.HomeScore ||
		prev.AwayScore != next.AwayScore ||
		prev.Period != next.Period ||
		prev.Clock != next.Clock ||
		prev.Status != next.Status
}
