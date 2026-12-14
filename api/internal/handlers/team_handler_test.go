package handlers

import (
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/ryanmogauro/6man/api/internal/models"
)

func init() { gin.SetMode(gin.TestMode) }

// newTeamRouter wires the routes exactly as cmd/server/main.go does, so the
// tests exercise real path-parameter binding rather than a simplified stand-in.
func newTeamRouter(store TeamStore) *gin.Engine {
	h := NewTeamHandler(store)
	r := gin.New()
	r.GET("/teams", h.ListTeams)
	r.GET("/teams/:id", h.GetTeamOverView)
	r.GET("/teams/:id/roster/:season", h.GetTeamRoster)
	r.GET("/teams/:id/draft-history", h.GetTeamDraftHistory)
	r.GET("/draft/:season", h.GetDraftPicksBySeason)
	return r
}

func doGET(t *testing.T, r *gin.Engine, path string) *httptest.ResponseRecorder {
	t.Helper()
	rec := httptest.NewRecorder()
	r.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, path, nil))
	return rec
}

func decode(t *testing.T, rec *httptest.ResponseRecorder) map[string]json.RawMessage {
	t.Helper()
	var out map[string]json.RawMessage
	if err := json.Unmarshal(rec.Body.Bytes(), &out); err != nil {
		t.Fatalf("response is not a JSON object: %v\nbody: %s", err, rec.Body.String())
	}
	return out
}

func TestGetTeamOverView_RejectsNonNumericID(t *testing.T) {
	r := newTeamRouter(&fakeTeamStore{})
	rec := doGET(t, r, "/teams/not-a-number")
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("got status %d, want %d", rec.Code, http.StatusBadRequest)
	}
}

func TestGetTeamOverView_ReturnsAllSections(t *testing.T) {
	store := &fakeTeamStore{
		teamCoaches: func(int64, int) ([]models.TeamCoach, error) {
			return []models.TeamCoach{{CoachName: "Joe Mazzulla", CoachType: "Head Coach"}}, nil
		},
		teamAwards: func(int64) ([]models.TeamAward, error) {
			return []models.TeamAward{{ID: 1, AwardType: "Finals", YearAwarded: 2024}}, nil
		},
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738")
	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200; body: %s", rec.Code, rec.Body.String())
	}

	body := decode(t, rec)
	for _, key := range []string{"team", "last_five_games", "season_ranks", "standings",
		"coaches", "awards", "next_game", "top_players"} {
		if _, ok := body[key]; !ok {
			t.Errorf("response is missing key %q", key)
		}
	}
}

// A team with no accolades must serialize as [], not null; a null would break
// clients that iterate the field directly.
func TestGetTeamOverView_EmptyAwardsIsArrayNotNull(t *testing.T) {
	store := &fakeTeamStore{
		teamAwards: func(int64) ([]models.TeamAward, error) { return nil, nil },
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738")
	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}
	if got := string(decode(t, rec)["awards"]); got != "[]" {
		t.Errorf("awards = %s, want []", got)
	}
}

// standings is now a three-team window, not a single object. Clients decode it
// as an array.
func TestGetTeamOverView_StandingsIsAWindowOfTeams(t *testing.T) {
	store := &fakeTeamStore{
		teamStandings: func(int64) ([]models.TeamStandings, error) {
			return []models.TeamStandings{
				{TeamID: 1, Abbreviation: "DET", Conference: "East", PlayoffRank: 1, Wins: 60, Losses: 22},
				{TeamID: 2, Abbreviation: "BOS", Conference: "East", PlayoffRank: 2, Wins: 56, Losses: 26},
				{TeamID: 3, Abbreviation: "NYK", Conference: "East", PlayoffRank: 3, Wins: 53, Losses: 29},
			}, nil
		},
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738")
	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}

	var standings []models.TeamStandings
	if err := json.Unmarshal(decode(t, rec)["standings"], &standings); err != nil {
		t.Fatalf("standings is not a JSON array: %v", err)
	}
	if len(standings) != 3 {
		t.Fatalf("got %d standings rows, want 3", len(standings))
	}
	for i, s := range standings {
		if s.PlayoffRank != i+1 {
			t.Errorf("row %d has rank %d, want %d — order not preserved", i, s.PlayoffRank, i+1)
		}
		if s.Abbreviation == "" {
			t.Errorf("row %d has no abbreviation; clients cannot identify the team", i)
		}
	}
}

func TestGetTeamOverView_EmptyStandingsIsArrayNotNull(t *testing.T) {
	store := &fakeTeamStore{
		teamStandings: func(int64) ([]models.TeamStandings, error) {
			return []models.TeamStandings{}, nil
		},
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738")
	if got := string(decode(t, rec)["standings"]); got != "[]" {
		t.Errorf("standings = %s, want []", got)
	}
}

func TestGetTeamOverView_PropagatesRepositoryError(t *testing.T) {
	store := &fakeTeamStore{
		teamAwards: func(int64) ([]models.TeamAward, error) {
			return nil, errors.New("boom")
		},
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738")
	if rec.Code != http.StatusInternalServerError {
		t.Fatalf("got status %d, want 500", rec.Code)
	}
}

// The overview must ask for the current season's staff.
func TestGetTeamOverView_UsesCurrentSeasonForCoaches(t *testing.T) {
	var gotSeason int
	store := &fakeTeamStore{
		currentSeasonID: func() int { return 20240 },
		teamCoaches: func(_ int64, season int) ([]models.TeamCoach, error) {
			gotSeason = season
			return nil, nil
		},
	}
	if rec := doGET(t, newTeamRouter(store), "/teams/1610612738"); rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}
	if gotSeason != 20240 {
		t.Errorf("coaches fetched for season %d, want 20240", gotSeason)
	}
}

func TestGetTeamRoster_ValidatesParams(t *testing.T) {
	tests := []struct {
		name string
		path string
		want int
	}{
		{"valid", "/teams/1610612738/roster/20240", http.StatusOK},
		{"bad team id", "/teams/abc/roster/20240", http.StatusBadRequest},
		{"bad season", "/teams/1610612738/roster/abc", http.StatusBadRequest},
	}
	r := newTeamRouter(&fakeTeamStore{})
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if rec := doGET(t, r, tc.path); rec.Code != tc.want {
				t.Errorf("got status %d, want %d", rec.Code, tc.want)
			}
		})
	}
}

func TestGetTeamRoster_IncludesRosterAndCoaches(t *testing.T) {
	store := &fakeTeamStore{
		teamRoster: func(int64, int) ([]models.TeamRosterPlayer, error) {
			return []models.TeamRosterPlayer{{PlayerID: 1, FullName: "Jayson Tatum"}}, nil
		},
		teamCoaches: func(int64, int) ([]models.TeamCoach, error) {
			return []models.TeamCoach{{CoachName: "Joe Mazzulla", CoachType: "Head Coach"}}, nil
		},
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738/roster/20240")
	body := decode(t, rec)
	for _, key := range []string{"roster", "coaches"} {
		if _, ok := body[key]; !ok {
			t.Errorf("response missing key %q", key)
		}
	}
}

func TestGetDraftPicksBySeason(t *testing.T) {
	tests := []struct {
		name       string
		path       string
		wantStatus int
		wantBody   string
	}{
		{"rejects non-numeric season", "/draft/twenty-24", http.StatusBadRequest, ""},
		{"empty season yields empty array", "/draft/1850", http.StatusOK, "[]"},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			r := newTeamRouter(&fakeTeamStore{})
			rec := doGET(t, r, tc.path)
			if rec.Code != tc.wantStatus {
				t.Fatalf("got status %d, want %d", rec.Code, tc.wantStatus)
			}
			if tc.wantBody != "" && rec.Body.String() != tc.wantBody {
				t.Errorf("body = %s, want %s", rec.Body.String(), tc.wantBody)
			}
		})
	}
}

// The season is a text column, so the handler must forward it as the caller
// typed it rather than reformatting it through an int round-trip.
func TestGetDraftPicksBySeason_ForwardsSeasonVerbatim(t *testing.T) {
	store := &fakeTeamStore{}
	if rec := doGET(t, newTeamRouter(store), "/draft/1998"); rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}
	if len(store.draftPicksBySeasonCalled) != 1 || store.draftPicksBySeasonCalled[0] != "1998" {
		t.Errorf("repository called with %v, want [1998]", store.draftPicksBySeasonCalled)
	}
}

func TestGetDraftPicksBySeason_ReturnsPicks(t *testing.T) {
	store := &fakeTeamStore{
		draftPicksBySeason: func(string) ([]models.DraftPick, error) {
			return []models.DraftPick{
				{ID: 5683, Season: "2024", OverallPick: 1, PlayerName: "Zaccharie Risacher", Abbreviation: "ATL"},
			}, nil
		},
	}
	rec := doGET(t, newTeamRouter(store), "/draft/2024")
	var picks []models.DraftPick
	if err := json.Unmarshal(rec.Body.Bytes(), &picks); err != nil {
		t.Fatalf("unmarshal: %v", err)
	}
	if len(picks) != 1 || picks[0].Abbreviation != "ATL" {
		t.Errorf("got %+v, want one ATL pick", picks)
	}
}

func TestGetTeamDraftHistory_EmptyIsArrayNotNull(t *testing.T) {
	rec := doGET(t, newTeamRouter(&fakeTeamStore{}), "/teams/1610612738/draft-history")
	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}
	if rec.Body.String() != "[]" {
		t.Errorf("body = %s, want []", rec.Body.String())
	}
}

// ---------------------------------------------------------------------------
// next_game
// ---------------------------------------------------------------------------

func int16p(v int16) *int16 { return &v }
func strp(v string) *string { return &v }

// The end of a schedule is a real state, not a failure: next_game is null and
// the rest of the overview still renders.
func TestGetTeamOverView_NextGameIsNullWhenNoneScheduled(t *testing.T) {
	store := &fakeTeamStore{
		nextGame: func(int64) (*models.NextGame, error) { return nil, nil },
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738")
	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200; body: %s", rec.Code, rec.Body.String())
	}
	if got := string(decode(t, rec)["next_game"]); got != "null" {
		t.Errorf("next_game = %s, want null", got)
	}
}

// A game in progress carries the score, period and clock through, and flags
// itself so the client does not have to compare status strings.
func TestGetTeamOverView_NextGameCarriesLiveDetail(t *testing.T) {
	store := &fakeTeamStore{
		nextGame: func(teamID int64) (*models.NextGame, error) {
			return &models.NextGame{
				GameID:       22600400,
				Status:       "Live",
				IsLive:       true,
				IsHome:       true,
				HomeTeamID:   teamID,
				AwayTeamID:   1610612747,
				HomeTeamAbbr: "BOS",
				AwayTeamAbbr: "LAL",
				HomeScore:    int16p(58),
				AwayScore:    int16p(61),
				Period:       int16p(3),
				Clock:        strp("PT05M12.00S"),
			}, nil
		},
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738")
	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}

	var got models.NextGame
	if err := json.Unmarshal(decode(t, rec)["next_game"], &got); err != nil {
		t.Fatalf("next_game did not decode: %v", err)
	}
	if !got.IsLive {
		t.Error("is_live = false, want true for a game in progress")
	}
	if got.HomeScore == nil || *got.HomeScore != 58 {
		t.Errorf("home_score = %v, want 58", got.HomeScore)
	}
	if got.Period == nil || *got.Period != 3 {
		t.Errorf("period = %v, want 3", got.Period)
	}
	if got.Clock == nil || *got.Clock != "PT05M12.00S" {
		t.Errorf("clock = %v, want PT05M12.00S", got.Clock)
	}
}

// A scheduled game has no score yet. The nulls must survive serialization
// rather than becoming 0, which a client would render as a 0-0 tie.
func TestGetTeamOverView_ScheduledGameHasNullScores(t *testing.T) {
	store := &fakeTeamStore{
		nextGame: func(int64) (*models.NextGame, error) {
			return &models.NextGame{GameID: 22600401, Status: "Upcoming", IsLive: false}, nil
		},
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738")

	var raw map[string]json.RawMessage
	if err := json.Unmarshal(decode(t, rec)["next_game"], &raw); err != nil {
		t.Fatalf("next_game did not decode: %v", err)
	}
	for _, key := range []string{"home_score", "away_score", "period", "clock"} {
		if got := string(raw[key]); got != "null" {
			t.Errorf("%s = %s, want null on a scheduled game", key, got)
		}
	}
}

func TestGetTeamOverView_PropagatesNextGameError(t *testing.T) {
	store := &fakeTeamStore{
		nextGame: func(int64) (*models.NextGame, error) {
			return nil, errors.New("next game lookup failed")
		},
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738")
	if rec.Code != http.StatusInternalServerError {
		t.Fatalf("got status %d, want %d", rec.Code, http.StatusInternalServerError)
	}
}

// ---------------------------------------------------------------------------
// top_players
// ---------------------------------------------------------------------------

// A team with no rated games must serialize as [], not null.
func TestGetTeamOverView_EmptyTopPlayersIsArrayNotNull(t *testing.T) {
	store := &fakeTeamStore{
		topPlayersBySixMan: func(int64, int, int) ([]models.TeamTopPlayer, error) {
			return nil, nil
		},
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738")
	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}
	if got := string(decode(t, rec)["top_players"]); got != "[]" {
		t.Errorf("top_players = %s, want []", got)
	}
}

// The handler must ask for the current season and for exactly three players;
// passing the raw path id or a different limit would silently change the block.
func TestGetTeamOverView_TopPlayersUsesCurrentSeasonAndCount(t *testing.T) {
	var gotTeam int64
	var gotSeason, gotLimit int
	store := &fakeTeamStore{
		currentSeasonID: func() int { return 20260 },
		topPlayersBySixMan: func(teamID int64, seasonID, limit int) ([]models.TeamTopPlayer, error) {
			gotTeam, gotSeason, gotLimit = teamID, seasonID, limit
			return nil, nil
		},
	}
	if rec := doGET(t, newTeamRouter(store), "/teams/1610612743"); rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}
	if gotTeam != 1610612743 {
		t.Errorf("teamID = %d, want 1610612743", gotTeam)
	}
	if gotSeason != 20260 {
		t.Errorf("seasonID = %d, want 20260 from GetCurrentSeasonID", gotSeason)
	}
	if gotLimit != topPlayerCount {
		t.Errorf("limit = %d, want %d", gotLimit, topPlayerCount)
	}
}

// The four requested numbers plus the sample size must all reach the wire. A
// player with a handful of games is served as-is — see TeamTopPlayer on why no
// minimum is applied — so games_played is the field that makes that readable.
func TestGetTeamOverView_TopPlayersCarryAveragesAndSampleSize(t *testing.T) {
	store := &fakeTeamStore{
		topPlayersBySixMan: func(int64, int, int) ([]models.TeamTopPlayer, error) {
			return []models.TeamTopPlayer{
				{PlayerID: 203076, FullName: "Anthony Davis", GamesPlayed: 4,
					AvgSixManRating: 8.08, PPG: 27.5, APG: 4.2, RPG: 11.8},
			}, nil
		},
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612750")

	var got []models.TeamTopPlayer
	if err := json.Unmarshal(decode(t, rec)["top_players"], &got); err != nil {
		t.Fatalf("top_players did not decode: %v", err)
	}
	if len(got) != 1 {
		t.Fatalf("got %d players, want 1", len(got))
	}
	p := got[0]
	if p.AvgSixManRating != 8.08 || p.PPG != 27.5 || p.APG != 4.2 || p.RPG != 11.8 {
		t.Errorf("averages did not survive: %+v", p)
	}
	if p.GamesPlayed != 4 {
		t.Errorf("games_played = %d, want 4", p.GamesPlayed)
	}
}

func TestGetTeamOverView_PropagatesTopPlayersError(t *testing.T) {
	store := &fakeTeamStore{
		topPlayersBySixMan: func(int64, int, int) ([]models.TeamTopPlayer, error) {
			return nil, errors.New("top players lookup failed")
		},
	}
	rec := doGET(t, newTeamRouter(store), "/teams/1610612738")
	if rec.Code != http.StatusInternalServerError {
		t.Fatalf("got status %d, want %d", rec.Code, http.StatusInternalServerError)
	}
}

func TestGetTeamSeasonGames_SplitsByStatus(t *testing.T) {
	now := time.Now()
	store := &fakeTeamStore{
		teamSeasonGames: func(int64, int) ([]models.TeamSeasonGame, error) {
			return []models.TeamSeasonGame{
				{GameID: 1, Status: "Final/OT2", SeasonID: 20260, GameDate: now.Add(-48 * time.Hour)},
				{GameID: 2, Status: "Live", SeasonID: 20260, GameDate: now.Add(-time.Hour)},
				{GameID: 3, Status: "Live", SeasonID: 20260, GameDate: now.Add(-72 * time.Hour)},
				{GameID: 4, Status: "Upcoming", SeasonID: 20260, GameDate: now.Add(48 * time.Hour)},
			}, nil
		},
	}
	r := gin.New()
	r.GET("/teams/:id/games/:season", NewTeamHandler(store).GetTeamSeasonGames)

	body := decode(t, doGET(t, r, "/teams/1/games/2026"))

	var live models.TeamSeasonGame
	if err := json.Unmarshal(body["live_game"], &live); err != nil || live.GameID != 2 {
		t.Fatalf("live_game = %s, want game 2", body["live_game"])
	}
	for key, want := range map[string]int64{"past_regular_season": 1, "upcoming_regular_season": 4} {
		var games []models.TeamSeasonGame
		if err := json.Unmarshal(body[key], &games); err != nil || len(games) != 1 || games[0].GameID != want {
			t.Fatalf("%s = %s, want only game %d", key, body[key], want)
		}
	}
}

func TestGetTeamSeasonGames_NullLiveGameWhenNoneInProgress(t *testing.T) {
	r := gin.New()
	r.GET("/teams/:id/games/:season", NewTeamHandler(&fakeTeamStore{}).GetTeamSeasonGames)

	body := decode(t, doGET(t, r, "/teams/1/games/2026"))

	if got := string(body["live_game"]); got != "null" {
		t.Fatalf("live_game = %q, want null", got)
	}
}
