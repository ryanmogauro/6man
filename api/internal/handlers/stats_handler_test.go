package handlers

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"testing"

	"github.com/gin-gonic/gin"
	"github.com/ryanmogauro/6man/api/internal/models"
)

// Every stats endpoint shares the same shape: parse :year, delegate, return
// JSON. This table keeps all eleven honest about validation and error mapping
// so a new one cannot be added without the same guarantees.
func statsRoutes(h *StatsHandler) map[string]gin.HandlerFunc {
	return map[string]gin.HandlerFunc{
		"/stats/leaders/:year":             h.GetStatLeadersByYear,
		"/stats/leaders/:year/ppg":         h.GetTopPPG,
		"/stats/leaders/:year/apg":         h.GetTopAPG,
		"/stats/leaders/:year/rpg":         h.GetTopRPG,
		"/stats/leaders/:year/spg":         h.GetTopSPG,
		"/stats/leaders/:year/bpg":         h.GetTopBPG,
		"/stats/leaders/:year/topg":        h.GetTopTOPG,
		"/stats/leaders/:year/fgapg":       h.GetTopFGAPG,
		"/stats/leaders/:year/3fgapg":      h.GetTop3FGAPG,
		"/stats/leaders/:year/fgp":         h.GetTopFGP,
		"/stats/leaders/:year/ftapg":       h.GetTopFTA,
		"/stats/teams/leaders/:year":       h.GetTeamStatLeadersByYear,
		"/stats/teams/leaders/:year/:stat": h.GetTeamStatRankings,
	}
}

func statsRouter(store StatsStore) (*gin.Engine, []string) {
	h := NewStatsHandler(store)
	r := gin.New()
	var paths []string
	for pattern, fn := range statsRoutes(h) {
		r.GET(pattern, fn)
		paths = append(paths, pattern)
	}
	return r, paths
}

func concretePath(pattern, year string) string {
	out := ""
	for _, seg := range splitPath(pattern) {
		if seg == ":year" {
			seg = year
		}
		if seg == ":stat" {
			seg = "ppg"
		}
		out += "/" + seg
	}
	return out
}

func splitPath(p string) []string {
	var segs []string
	cur := ""
	for _, ch := range p {
		if ch == '/' {
			if cur != "" {
				segs = append(segs, cur)
			}
			cur = ""
			continue
		}
		cur += string(ch)
	}
	if cur != "" {
		segs = append(segs, cur)
	}
	return segs
}

func TestStatsHandlers_RejectNonNumericYear(t *testing.T) {
	r, paths := statsRouter(&fakeStatsStore{})
	for _, pattern := range paths {
		t.Run(pattern, func(t *testing.T) {
			rec := doGET(t, r, concretePath(pattern, "not-a-year"))
			if rec.Code != http.StatusBadRequest {
				t.Errorf("got status %d, want 400", rec.Code)
			}
		})
	}
}

func TestStatsHandlers_PropagateRepositoryError(t *testing.T) {
	store := &fakeStatsStore{err: errors.New("db down")}
	r, paths := statsRouter(store)
	for _, pattern := range paths {
		t.Run(pattern, func(t *testing.T) {
			rec := doGET(t, r, concretePath(pattern, "2024"))
			if rec.Code != http.StatusInternalServerError {
				t.Errorf("got status %d, want 500", rec.Code)
			}
		})
	}
}

func TestStatsHandlers_PassYearThrough(t *testing.T) {
	store := &fakeStatsStore{ranking: []models.PlayerStatRanking{{PlayerID: 1, FullName: "x"}}}
	r, paths := statsRouter(store)
	for _, pattern := range paths {
		store.gotYears = nil
		rec := doGET(t, r, concretePath(pattern, "2024"))
		if rec.Code != http.StatusOK {
			t.Errorf("%s: got status %d, want 200", pattern, rec.Code)
			continue
		}
		if len(store.gotYears) != 1 || store.gotYears[0] != 2024 {
			t.Errorf("%s: repository saw years %v, want [2024]", pattern, store.gotYears)
		}
	}
}

func TestTeamStatRankings_PassStatThrough(t *testing.T) {
	store := &fakeStatsStore{teamRanking: []models.TeamStatRanking{{TeamID: 1, TeamAbbr: "BOS"}}}
	h := NewStatsHandler(store)
	r := gin.New()
	r.GET("/stats/teams/leaders/:year/:stat", h.GetTeamStatRankings)

	for _, stat := range []string{"ppg", "6man", "drtg"} {
		store.gotStats = nil
		rec := doGET(t, r, "/stats/teams/leaders/2026/"+stat)
		if rec.Code != http.StatusOK {
			t.Errorf("%s: got status %d, want 200", stat, rec.Code)
			continue
		}
		if len(store.gotStats) != 1 || store.gotStats[0] != stat {
			t.Errorf("%s: repository saw stats %v", stat, store.gotStats)
		}
	}
}

func TestTeamStatRankings_UnknownStatIsNotFound(t *testing.T) {
	store := &fakeStatsStore{teamErr: fmt.Errorf("%w: %q", models.ErrUnknownTeamStat, "nonsense")}
	h := NewStatsHandler(store)
	r := gin.New()
	r.GET("/stats/teams/leaders/:year/:stat", h.GetTeamStatRankings)

	rec := doGET(t, r, "/stats/teams/leaders/2026/nonsense")
	if rec.Code != http.StatusNotFound {
		t.Fatalf("got status %d, want 404", rec.Code)
	}

	var body struct {
		Error     string   `json:"error"`
		Available []string `json:"available"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatalf("decode body: %v", err)
	}
	if body.Error == "" {
		t.Error("404 body has no error message")
	}
	if len(body.Available) == 0 {
		t.Error("404 body does not list the available stats")
	}
}

func TestTeamStatRankings_OtherErrorsAre500(t *testing.T) {
	store := &fakeStatsStore{teamErr: errors.New("db down")}
	h := NewStatsHandler(store)
	r := gin.New()
	r.GET("/stats/teams/leaders/:year/:stat", h.GetTeamStatRankings)

	rec := doGET(t, r, "/stats/teams/leaders/2026/ppg")
	if rec.Code != http.StatusInternalServerError {
		t.Fatalf("got status %d, want 500", rec.Code)
	}
}

func TestTeamStatLeaders_ReturnsBareArray(t *testing.T) {
	store := &fakeStatsStore{teamLeaders: []models.TeamStatLeader{
		{TeamID: 1610612738, TeamName: "Celtics", TeamAbbr: "BOS",
			Description: "Points Per Game", Value: "118.4", Rank: 1},
	}}
	h := NewStatsHandler(store)
	r := gin.New()
	r.GET("/stats/teams/leaders/:year", h.GetTeamStatLeadersByYear)

	rec := doGET(t, r, "/stats/teams/leaders/2026")
	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}

	var got []models.TeamStatLeader
	if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
		t.Fatalf("response is not an array of team stat leaders: %v", err)
	}
	if len(got) != 1 || got[0].TeamAbbr != "BOS" || got[0].Description != "Points Per Game" {
		t.Errorf("round-trip changed the payload: %+v", got)
	}
}
