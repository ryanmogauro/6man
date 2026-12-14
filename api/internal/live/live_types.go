package live

// BallDontLie /v1/box_scores/live response types.

type BDLBoxScoreResponse struct {
	Data []BDLBoxScore `json:"data"`
}

type BDLBoxScore struct {
	ID     int    `json:"id"`
	Status string `json:"status"` // ISO datetime (upcoming), "1st Qtr", "Halftime", "Final", etc.
	Period int    `json:"period"`
	Time   string `json:"time"`

	HomeTeam    BDLTeamBoxScore `json:"home_team"`
	VisitorTeam BDLTeamBoxScore `json:"visitor_team"`

	HomeTeamScore    int `json:"home_team_score"`
	VisitorTeamScore int `json:"visitor_team_score"`

	HomeQ1   *int `json:"home_q1"`
	HomeQ2   *int `json:"home_q2"`
	HomeQ3   *int `json:"home_q3"`
	HomeQ4   *int `json:"home_q4"`
	HomeOT1  *int `json:"home_ot1"`
	HomeOT2  *int `json:"home_ot2"`
	HomeOT3  *int `json:"home_ot3"`
	HomeOT4  *int `json:"home_ot4"`
	HomeOT5  *int `json:"home_ot5"`
	HomeOT6  *int `json:"home_ot6"`
	HomeOT7  *int `json:"home_ot7"`
	HomeOT8  *int `json:"home_ot8"`
	HomeOT9  *int `json:"home_ot9"`
	HomeOT10 *int `json:"home_ot10"`

	VisitorQ1   *int `json:"visitor_q1"`
	VisitorQ2   *int `json:"visitor_q2"`
	VisitorQ3   *int `json:"visitor_q3"`
	VisitorQ4   *int `json:"visitor_q4"`
	VisitorOT1  *int `json:"visitor_ot1"`
	VisitorOT2  *int `json:"visitor_ot2"`
	VisitorOT3  *int `json:"visitor_ot3"`
	VisitorOT4  *int `json:"visitor_ot4"`
	VisitorOT5  *int `json:"visitor_ot5"`
	VisitorOT6  *int `json:"visitor_ot6"`
	VisitorOT7  *int `json:"visitor_ot7"`
	VisitorOT8  *int `json:"visitor_ot8"`
	VisitorOT9  *int `json:"visitor_ot9"`
	VisitorOT10 *int `json:"visitor_ot10"`
}

type BDLTeamBoxScore struct {
	ID       int             `json:"id"`
	Name     string          `json:"name"`
	FullName string          `json:"full_name"`
	Players  []BDLPlayerStat `json:"players"`
}

type BDLPlayerStat struct {
	Player    BDLPlayer `json:"player"`
	Min       *string   `json:"min"`
	FGM       *int      `json:"fgm"`
	FGA       *int      `json:"fga"`
	FGPct     *float64  `json:"fg_pct"`
	FG3M      *int      `json:"fg3m"`
	FG3A      *int      `json:"fg3a"`
	FG3Pct    *float64  `json:"fg3_pct"`
	FTM       *int      `json:"ftm"`
	FTA       *int      `json:"fta"`
	FTPct     *float64  `json:"ft_pct"`
	OREB      *int      `json:"oreb"`
	DREB      *int      `json:"dreb"`
	REB       *int      `json:"reb"`
	AST       *int      `json:"ast"`
	STL       *int      `json:"stl"`
	BLK       *int      `json:"blk"`
	TOV       *int      `json:"turnover"`
	PF        *int      `json:"pf"`
	PTS       *int      `json:"pts"`
	PlusMinus *int      `json:"plus_minus"`
}

type BDLPlayer struct {
	ID        int    `json:"id"`
	FirstName string `json:"first_name"`
	LastName  string `json:"last_name"`
}

// BallDontLie /v2/odds response types.

type BDLOddsResponse struct {
	Data []BDLOddsEntry `json:"data"`
	Meta BDLOddsMeta    `json:"meta"`
}

type BDLOddsMeta struct {
	NextCursor *int `json:"next_cursor"`
}

// BDLOddsEntry is one odds record for a game from one vendor.
type BDLOddsEntry struct {
	GameID            int     `json:"game_id"`
	Vendor            string  `json:"vendor"`
	SpreadHomeValue   *string `json:"spread_home_value"`
	TotalValue        *string `json:"total_value"`
	MoneylineAwayOdds *int    `json:"moneyline_away_odds"`
	MoneylineHomeOdds *int    `json:"moneyline_home_odds"`
	UpdatedAt         string  `json:"updated_at"`
}

type GameStatus string

const (
	StatusUpcoming GameStatus = "Upcoming"
	StatusLive     GameStatus = "Live"
	StatusFinal    GameStatus = "Final"
)

// LiveGameState is the Hub's in-memory state for one game.
type LiveGameState struct {
	GameID     int `json:"game_id"`
	HomeTeamID int `json:"home_team_id"`
	AwayTeamID int `json:"away_team_id"`

	// The original BDL game ID — used to match odds (which are keyed by BDL ID)
	BDLGameID int `json:"-"`

	HomeScore int    `json:"home_score"`
	AwayScore int    `json:"away_score"`
	Period    int    `json:"period"`
	Clock     string `json:"clock"`

	Status    GameStatus `json:"status"`
	BDLStatus string     `json:"-"` // raw BDL status string, for debugging

	LineScore LiveLineScore `json:"line_score"`

	HomePlayers []LivePlayerStat `json:"home_players,omitempty"`
	AwayPlayers []LivePlayerStat `json:"away_players,omitempty"`

	// Live odds — merged from the Odds Poller, nil until first odds poll completes
	Odds *LiveOdds `json:"odds,omitempty"`
}

type LiveLineScore struct {
	HQ1    *int `json:"h_q1,omitempty"`
	HQ2    *int `json:"h_q2,omitempty"`
	HQ3    *int `json:"h_q3,omitempty"`
	HQ4    *int `json:"h_q4,omitempty"`
	HOT1   *int `json:"h_ot1,omitempty"`
	HOT2   *int `json:"h_ot2,omitempty"`
	HOT3   *int `json:"h_ot3,omitempty"`
	HOT4   *int `json:"h_ot4,omitempty"`
	HTotal *int `json:"h_total,omitempty"`

	AQ1    *int `json:"a_q1,omitempty"`
	AQ2    *int `json:"a_q2,omitempty"`
	AQ3    *int `json:"a_q3,omitempty"`
	AQ4    *int `json:"a_q4,omitempty"`
	AOT1   *int `json:"a_ot1,omitempty"`
	AOT2   *int `json:"a_ot2,omitempty"`
	AOT3   *int `json:"a_ot3,omitempty"`
	AOT4   *int `json:"a_ot4,omitempty"`
	ATotal *int `json:"a_total,omitempty"`
}

type LivePlayerStat struct {
	PlayerID  int      `json:"player_id"`
	TeamID    int      `json:"team_id"`
	Min       *int     `json:"min,omitempty"`
	FGM       *int     `json:"fgm,omitempty"`
	FGA       *int     `json:"fga,omitempty"`
	FGPct     *float64 `json:"fg_pct,omitempty"`
	FG3M      *int     `json:"fg3m,omitempty"`
	FG3A      *int     `json:"fg3a,omitempty"`
	FG3Pct    *float64 `json:"fg3_pct,omitempty"`
	FTM       *int     `json:"ftm,omitempty"`
	FTA       *int     `json:"fta,omitempty"`
	FTPct     *float64 `json:"ft_pct,omitempty"`
	OREB      *int     `json:"oreb,omitempty"`
	DREB      *int     `json:"dreb,omitempty"`
	REB       *int     `json:"reb,omitempty"`
	AST       *int     `json:"ast,omitempty"`
	STL       *int     `json:"stl,omitempty"`
	BLK       *int     `json:"blk,omitempty"`
	TOV       *int     `json:"tov,omitempty"`
	PF        *int     `json:"pf,omitempty"`
	PTS       *int     `json:"pts,omitempty"`
	PlusMinus *int     `json:"plus_minus,omitempty"`
}

type LiveOdds struct {
	Spread        *float64 `json:"spread,omitempty"`
	Total         *float64 `json:"total,omitempty"`
	MoneylineAway *int     `json:"moneyline_away,omitempty"`
	MoneylineHome *int     `json:"moneyline_home,omitempty"`
}

// MappedGame is what the Game Poller sends to the Hub after ID mapping and
// status normalization. It contains everything the Hub needs to update state.
type MappedGame struct {
	GameID     int
	BDLGameID  int
	HomeTeamID int
	AwayTeamID int
	HomeScore  int
	AwayScore  int
	Period     int
	Clock      string
	Status     GameStatus
	BDLStatus  string

	LineScore   LiveLineScore
	HomePlayers []LivePlayerStat
	AwayPlayers []LivePlayerStat

	RawBDL *BDLBoxScore
}

// MappedOdds is what the Odds Poller sends to the Hub after vendor selection.
// Keyed by BDL game ID since that's what the odds API returns.
type MappedOdds struct {
	BDLGameID     int
	Spread        *float64
	Total         *float64
	MoneylineAway *int
	MoneylineHome *int
}

type WSMessageType string

const (
	// MsgSnapshot is sent immediately on connect — full current state.
	MsgSnapshot WSMessageType = "snapshot"

	// MsgGamesUpdate is sent to /ws/games subscribers when any live game changes.
	// Carries compact summaries only (score, clock, period, status).
	MsgGamesUpdate WSMessageType = "games_update"

	// MsgGameUpdate is sent to /ws/games/:id subscribers when that specific game changes.
	// Carries full detail including player stats, line score, and live odds.
	MsgGameUpdate WSMessageType = "game_update"
)

type WSMessage struct {
	Type    WSMessageType `json:"type"`
	Payload interface{}   `json:"payload"`
}

// GameSummary is the /ws/games payload. It mirrors the REST GameWithTeams
// shape so clients can use one model for both.
type GameSummary struct {
	GameID     int     `json:"game_id"`
	SeasonID   int     `json:"season_id"`
	SeasonType int16   `json:"season_type"`
	GameDate   string  `json:"game_date"`
	HomeTeamID int     `json:"home_team_id"`
	AwayTeamID int     `json:"away_team_id"`
	Network    *string `json:"national_broadcaster"`

	HomeScore *int16     `json:"home_score,omitempty"`
	AwayScore *int16     `json:"away_score,omitempty"`
	Period    *int16     `json:"period,omitempty"`
	Clock     *string    `json:"clock,omitempty"`
	Status    GameStatus `json:"status"`
	UpdatedAt string     `json:"updated_at"`

	HomeTeamAbbreviation string `json:"home_team_abbreviation"`
	AwayTeamAbbreviation string `json:"away_team_abbreviation"`
	HomeTeamNickname     string `json:"home_team_nickname"`
	AwayTeamNickname     string `json:"away_team_nickname"`
	HomeTeamRecord       string `json:"home_team_record"`
	AwayTeamRecord       string `json:"away_team_record"`
}

// GameDetail is the /ws/games/:id payload.
type GameDetail struct {
	GameID      int              `json:"game_id"`
	HomeTeamID  int              `json:"home_team_id"`
	AwayTeamID  int              `json:"away_team_id"`
	HomeScore   int              `json:"home_score"`
	AwayScore   int              `json:"away_score"`
	Period      int              `json:"period"`
	Clock       string           `json:"clock"`
	Status      GameStatus       `json:"status"`
	LineScore   LiveLineScore    `json:"line_score"`
	HomePlayers []LivePlayerStat `json:"home_players,omitempty"`
	AwayPlayers []LivePlayerStat `json:"away_players,omitempty"`
	Odds        *LiveOdds        `json:"odds,omitempty"`
}
