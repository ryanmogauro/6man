package live

import (
	"log"
	"time"

	"github.com/gorilla/websocket"
)

const (
	// writeWait is how long a write to the client can take before timing out.
	writeWait = 10 * time.Second

	// pongWait is how long we wait to receive a pong from the client.
	// If no pong is received within this window, the connection is closed.
	pongWait = 60 * time.Second

	// pingPeriod is how often we send a ping to the client. Must be less than pongWait.
	pingPeriod = (pongWait * 9) / 10

	// maxMessageSize is the max size of a message received from the client.
	// Clients don't send us data in this app, so this is a safety limit only.
	maxMessageSize = 512
)

// Client is a single WebSocket connection. The Hub communicates with it only
// through send.
type Client struct {
	conn *websocket.Conn

	// send holds outbound messages until writePump forwards them.
	send chan []byte

	// closed records that the Hub has closed send. Only the Hub's goroutine
	// reads or writes it, so it needs no synchronization — see Hub.dropClient,
	// which is the only place send is ever closed.
	closed bool
}

// NewClientForHub creates a Client for an upgraded connection.
func NewClientForHub(conn *websocket.Conn) *Client {
	return &Client{
		conn: conn,
		send: make(chan []byte, 16),
	}
}

// StartWritePump runs the write loop. Call it in a goroutine.
func (c *Client) StartWritePump() {
	c.writePump()
}

// StartReadPump blocks until the connection closes.
func (c *Client) StartReadPump(hub *Hub) {
	c.readPump(hub)
}

// writePump forwards send to the connection and pings to keep it alive.
func (c *Client) writePump() {
	ticker := time.NewTicker(pingPeriod)
	defer func() {
		ticker.Stop()
		c.conn.Close()
	}()

	for {
		select {
		case msg, ok := <-c.send:
			c.conn.SetWriteDeadline(time.Now().Add(writeWait))

			if !ok {
				// Hub closed the channel — send a close frame and exit.
				c.conn.WriteMessage(websocket.CloseMessage, []byte{})
				return
			}

			if err := c.conn.WriteMessage(websocket.TextMessage, msg); err != nil {
				log.Printf("[client] write error: %v", err)
				return
			}

		case <-ticker.C:
			c.conn.SetWriteDeadline(time.Now().Add(writeWait))
			if err := c.conn.WriteMessage(websocket.PingMessage, nil); err != nil {
				log.Printf("[client] ping error: %v", err)
				return
			}
		}
	}
}

// readPump discards incoming messages; reading is needed to process pongs and
// detect closes. It unregisters the client on exit.
func (c *Client) readPump(hub *Hub) {
	defer func() {
		hub.unregister <- c
		c.conn.Close()
	}()

	c.conn.SetReadLimit(maxMessageSize)
	c.conn.SetReadDeadline(time.Now().Add(pongWait))
	c.conn.SetPongHandler(func(string) error {
		c.conn.SetReadDeadline(time.Now().Add(pongWait))
		return nil
	})

	for {
		_, _, err := c.conn.ReadMessage()
		if err != nil {
			if websocket.IsUnexpectedCloseError(err,
				websocket.CloseGoingAway,
				websocket.CloseAbnormalClosure,
			) {
				log.Printf("[client] unexpected close: %v", err)
			}
			return
		}
	}
}
