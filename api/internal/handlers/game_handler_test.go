package handlers

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
)

func newGameRouter(store GameStore) *gin.Engine {
	h := NewGameHandler(store, &fakeTeamStore{})
	r := gin.New()
	r.GET("/games", h.ListGames)
	r.GET("/games/:id", h.GetGame)
	return r
}

func TestListGames_RequiresDateParam(t *testing.T) {
	rec := doGET(t, newGameRouter(&fakeGameStore{}), "/games")
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("got status %d, want 400", rec.Code)
	}
}

func TestListGames_RejectsMalformedDate(t *testing.T) {
	for _, bad := range []string{"2024-13-45", "03-01-2024", "yesterday"} {
		t.Run(bad, func(t *testing.T) {
			rec := doGET(t, newGameRouter(&fakeGameStore{}), "/games?date="+bad)
			if rec.Code != http.StatusBadRequest {
				t.Errorf("got status %d, want 400", rec.Code)
			}
		})
	}
}

func TestListGames_ParsesDateCorrectly(t *testing.T) {
	store := &fakeGameStore{}
	rec := doGET(t, newGameRouter(store), "/games?date=2024-03-01")
	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}
	if len(store.gotDates) != 1 {
		t.Fatalf("repository called %d times, want 1", len(store.gotDates))
	}
	want := time.Date(2024, 3, 1, 0, 0, 0, 0, time.UTC)
	if !store.gotDates[0].Equal(want) {
		t.Errorf("parsed date = %v, want %v", store.gotDates[0], want)
	}
}

func TestGetGame_RejectsNonNumericID(t *testing.T) {
	rec := doGET(t, newGameRouter(&fakeGameStore{}), "/games/abc")
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("got status %d, want 400", rec.Code)
	}
}

// Overtime statuses must take the same branch as "Final".
func TestGetDetailedGamesByID_OvertimeStatusesTakeFinalBranch(t *testing.T) {
	h := NewGameHandler(&fakeGameStore{}, &fakeTeamStore{})
	r := gin.New()
	r.POST("/games/:id/detailed", h.GetDetailedGamesByID)

	// Keys only present on the live/final branch.
	finalOnly := []string{"home_team_player_logs", "away_team_player_logs", "scorebox"}

	for _, status := range []string{"final", "Final", "Final/OT", "Final/OT2", "Final/OT5"} {
		t.Run(status, func(t *testing.T) {
			body := `{"home_team_id":1610612755,"away_team_id":1610612764,"status":"` + status + `"}`
			req := httptest.NewRequest(http.MethodPost, "/games/22300148/detailed", strings.NewReader(body))
			req.Header.Set("Content-Type", "application/json")
			rec := httptest.NewRecorder()
			r.ServeHTTP(rec, req)

			if rec.Code != http.StatusOK {
				t.Fatalf("got status %d, want 200; body: %s", rec.Code, rec.Body.String())
			}
			var out map[string]json.RawMessage
			if err := json.Unmarshal(rec.Body.Bytes(), &out); err != nil {
				t.Fatalf("unmarshal: %v", err)
			}
			for _, key := range finalOnly {
				if _, ok := out[key]; !ok {
					t.Errorf("status %q did not take the final branch: missing %q", status, key)
				}
			}
			// The raw status is echoed back so clients keep the OT detail.
			var echoed string
			if err := json.Unmarshal(out["status"], &echoed); err != nil {
				t.Fatalf("status key: %v", err)
			}
			if echoed != status {
				t.Errorf("echoed status = %q, want the original %q", echoed, status)
			}
		})
	}
}

func TestGetDetailedGamesByID_UpcomingStillWorks(t *testing.T) {
	h := NewGameHandler(&fakeGameStore{}, &fakeTeamStore{})
	r := gin.New()
	r.POST("/games/:id/detailed", h.GetDetailedGamesByID)

	body := `{"home_team_id":1,"away_team_id":2,"status":"upcoming"}`
	req := httptest.NewRequest(http.MethodPost, "/games/1/detailed", strings.NewReader(body))
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	r.ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}
	var out map[string]json.RawMessage
	json.Unmarshal(rec.Body.Bytes(), &out)
	// The upcoming branch must not emit the box-score blocks.
	if _, ok := out["home_team_player_logs"]; ok {
		t.Error("upcoming status took the final branch")
	}
}
