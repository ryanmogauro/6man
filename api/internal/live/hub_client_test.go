package live

import (
	"context"
	"encoding/json"
	"testing"
	"time"
)

// drainClosed reports whether c.send is closed, draining whatever is buffered.
// Receiving on a closed channel yields ok == false once it is empty.
func drainClosed(c *Client, timeout time.Duration) bool {
	deadline := time.After(timeout)
	for {
		select {
		case _, ok := <-c.send:
			if !ok {
				return true
			}
		case <-deadline:
			return false
		}
	}
}

// TestDropThenUnregisterDoesNotPanic covers the teardown of every slow client:
// sendToClient drops it, then its readPump queues an unregister for it.
func TestDropThenUnregisterDoesNotPanic(t *testing.T) {
	h := NewHub(nil, nil)
	c := NewClientForHub(nil)

	h.handleRegister(registration{client: c, gameID: 0})

	// Fill the send buffer so the next send takes the default branch.
	for i := 0; i < cap(c.send); i++ {
		c.send <- []byte("x")
	}

	h.sendToClient(c, WSMessage{Type: MsgGamesUpdate, Payload: []GameSummary{}})

	if !c.closed {
		t.Fatal("full send buffer should have dropped the client")
	}
	if _, ok := h.gamesSubscribers[c]; ok {
		t.Error("dropped client is still in gamesSubscribers")
	}

	// The readPump's unregister arrives after the drop. This must not panic.
	h.handleUnregister(c)

	if !drainClosed(c, time.Second) {
		t.Error("send channel was never closed")
	}
}

// TestDoubleUnregisterDoesNotPanic covers a client queued on unregister twice,
// which a reconnect storm can produce.
func TestDoubleUnregisterDoesNotPanic(t *testing.T) {
	h := NewHub(nil, nil)
	c := NewClientForHub(nil)

	h.handleRegister(registration{client: c, gameID: 7})
	h.handleUnregister(c)
	h.handleUnregister(c)

	if !drainClosed(c, time.Second) {
		t.Error("send channel was never closed")
	}
	if _, ok := h.gameSubscribers[7]; ok {
		t.Error("empty game subscriber map was not cleaned up")
	}
}

// TestRegisterAfterUnregisterIsIgnored covers the ordering hazard in Run's
// select: register and unregister are separate cases, so a connection that
// dies immediately can have both queued and the unregister picked first.
// Registering afterwards would hand the subscriber maps a client whose send
// channel is already closed, and the next broadcast would panic on it.
func TestRegisterAfterUnregisterIsIgnored(t *testing.T) {
	h := NewHub(nil, nil)
	c := NewClientForHub(nil)

	h.handleUnregister(c)
	h.handleRegister(registration{client: c, gameID: 0})

	if _, ok := h.gamesSubscribers[c]; ok {
		t.Fatal("closed client was added to gamesSubscribers")
	}

	// A broadcast that still reaches the client through a caller's loop
	// variable must not send on the closed channel.
	h.sendToClient(c, WSMessage{Type: MsgGamesUpdate, Payload: []GameSummary{}})
}

// TestHubSurvivesSlowClient drives the real Run loop: one client never drains
// its buffer and gets dropped mid-tick, and the Hub has to keep serving the
// client that does drain.
func TestHubSurvivesSlowClient(t *testing.T) {
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	h := NewHub(nil, nil)
	h.register = make(chan registration)
	h.unregister = make(chan *Client)
	go h.Run(ctx)

	slow := NewClientForHub(nil)
	fast := NewClientForHub(nil)

	expectScore := func(score int16) {
		t.Helper()
		select {
		case data, ok := <-fast.send:
			if !ok {
				t.Fatal("fast client was dropped")
			}
			var msg struct {
				Type    WSMessageType `json:"type"`
				Payload []GameSummary `json:"payload"`
			}
			if err := json.Unmarshal(data, &msg); err != nil {
				t.Fatal(err)
			}
			if msg.Type != MsgGamesUpdate || len(msg.Payload) != 1 ||
				msg.Payload[0].HomeScore == nil || *msg.Payload[0].HomeScore != score {
				t.Fatalf("unexpected update for score %d: %s", score, data)
			}
		case <-time.After(5 * time.Second):
			t.Fatalf("timed out waiting for score %d", score)
		}
	}

	h.RegisterClient(slow, 0)
	h.RegisterClient(fast, 0)

	// Wait for the fast client on every tick while the slow client never drains.
	for i := 1; i <= cap(slow.send)+1; i++ {
		h.gameUpdates <- []MappedGame{{
			GameID:    22600171,
			BDLGameID: 18444567,
			HomeScore: i,
			AwayScore: i,
			Period:    2,
			Clock:     "5:00",
			Status:    StatusLive,
		}}
		expectScore(int16(i))
	}

	if !drainClosed(slow, 5*time.Second) {
		t.Fatal("slow client was never dropped")
	}

	// Its readPump would now queue an unregister for the already-closed client.
	select {
	case h.unregister <- slow:
	case <-time.After(5 * time.Second):
		t.Fatal("hub stopped before processing the unregister")
	}

	// The Hub must still be alive and broadcasting to the fast client.
	h.gameUpdates <- []MappedGame{{
		GameID:    22600171,
		BDLGameID: 18444567,
		HomeScore: 101,
		AwayScore: 99,
		Period:    4,
		Clock:     "0:12",
		Status:    StatusLive,
	}}
	expectScore(101)
}
