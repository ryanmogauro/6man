package handlers

import (
	"log"
	"net/http"
	"strconv"

	"github.com/gin-gonic/gin"
	"github.com/gorilla/websocket"
	"github.com/ryanmogauro/6man/api/internal/live"
)

// CheckOrigin accepts every origin. Restrict it if browser clients connect.
var upgrader = websocket.Upgrader{
	ReadBufferSize:  1024,
	WriteBufferSize: 1024,
	CheckOrigin: func(r *http.Request) bool {
		return true
	},
}

// WSHandler upgrades requests and registers clients with the Hub.
type WSHandler struct {
	hub *live.Hub
}

// NewWSHandler creates a WSHandler. hub must be non-nil and already running.
func NewWSHandler(hub *live.Hub) *WSHandler {
	return &WSHandler{hub: hub}
}

// HandleGames serves /ws/games: a snapshot of tracked games on connect, then
// summaries of the live games that change.
func (h *WSHandler) HandleGames(c *gin.Context) {
	conn, err := upgrader.Upgrade(c.Writer, c.Request, nil)
	if err != nil {
		log.Printf("[ws_handler] upgrade failed: %v", err)
		return
	}

	client := live.NewClientForHub(conn)

	// gameID 0 subscribes to all games.
	h.hub.RegisterClient(client, 0)

	go client.StartWritePump()

	// Blocks until the connection closes.
	client.StartReadPump(h.hub)
}

// HandleGame serves /ws/games/:id: a snapshot of the game on connect, then
// full detail whenever it changes.
func (h *WSHandler) HandleGame(c *gin.Context) {
	gameIDStr := c.Param("id")
	gameID, err := strconv.Atoi(gameIDStr)
	if err != nil || gameID <= 0 {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid game_id"})
		return
	}

	conn, err := upgrader.Upgrade(c.Writer, c.Request, nil)
	if err != nil {
		log.Printf("[ws_handler] upgrade failed for game %d: %v", gameID, err)
		return
	}

	client := live.NewClientForHub(conn)

	h.hub.RegisterClient(client, gameID)

	go client.StartWritePump()
	client.StartReadPump(h.hub)
}
