package models

// GameLineScores holds every period a game could reach, including OT5-OT10.
type GameLineScores struct {
	GameID     int64  `json:"game_id"`
	HomeTeamID int64  `json:"home_team_id"`
	AwayTeamID int64  `json:"away_team_id"`
	HQ1        *int16 `json:"h_q1,omitempty"`
	HQ2        *int16 `json:"h_q2,omitempty"`
	HQ3        *int16 `json:"h_q3,omitempty"`
	HQ4        *int16 `json:"h_q4,omitempty"`
	HOT1       *int16 `json:"h_ot1,omitempty"`
	HOT2       *int16 `json:"h_ot2,omitempty"`
	HOT3       *int16 `json:"h_ot3,omitempty"`
	HOT4       *int16 `json:"h_ot4,omitempty"`
	HOT5       *int16 `json:"h_ot5,omitempty"`
	HOT6       *int16 `json:"h_ot6,omitempty"`
	HOT7       *int16 `json:"h_ot7,omitempty"`
	HOT8       *int16 `json:"h_ot8,omitempty"`
	HOT9       *int16 `json:"h_ot9,omitempty"`
	HOT10      *int16 `json:"h_ot10,omitempty"`
	HTotal     *int16 `json:"h_total,omitempty"`
	AQ1        *int16 `json:"a_q1,omitempty"`
	AQ2        *int16 `json:"a_q2,omitempty"`
	AQ3        *int16 `json:"a_q3,omitempty"`
	AQ4        *int16 `json:"a_q4,omitempty"`
	AOT1       *int16 `json:"a_ot1,omitempty"`
	AOT2       *int16 `json:"a_ot2,omitempty"`
	AOT3       *int16 `json:"a_ot3,omitempty"`
	AOT4       *int16 `json:"a_ot4,omitempty"`
	AOT5       *int16 `json:"a_ot5,omitempty"`
	AOT6       *int16 `json:"a_ot6,omitempty"`
	AOT7       *int16 `json:"a_ot7,omitempty"`
	AOT8       *int16 `json:"a_ot8,omitempty"`
	AOT9       *int16 `json:"a_ot9,omitempty"`
	AOT10      *int16 `json:"a_ot10,omitempty"`
	ATotal     *int16 `json:"a_total,omitempty"`
}

// Scorebox contains quarter-by-quarter scoring data (Q1-Q4 + OT1-OT4 only)
type Scorebox struct {
	GameID     int64 `json:"game_id"`
	HomeTeamID int64 `json:"home_team_id"`
	AwayTeamID int64 `json:"away_team_id"`
	// Home team quarters
	HQ1    *int16 `json:"h_q1,omitempty"`
	HQ2    *int16 `json:"h_q2,omitempty"`
	HQ3    *int16 `json:"h_q3,omitempty"`
	HQ4    *int16 `json:"h_q4,omitempty"`
	HOT1   *int16 `json:"h_ot1,omitempty"`
	HOT2   *int16 `json:"h_ot2,omitempty"`
	HOT3   *int16 `json:"h_ot3,omitempty"`
	HOT4   *int16 `json:"h_ot4,omitempty"`
	HTOTAL *int16 `json:"h_total,omitempty"`
	// Away team quarters
	AQ1    *int16 `json:"a_q1,omitempty"`
	AQ2    *int16 `json:"a_q2,omitempty"`
	AQ3    *int16 `json:"a_q3,omitempty"`
	AQ4    *int16 `json:"a_q4,omitempty"`
	AOT1   *int16 `json:"a_ot1,omitempty"`
	AOT2   *int16 `json:"a_ot2,omitempty"`
	AOT3   *int16 `json:"a_ot3,omitempty"`
	AOT4   *int16 `json:"a_ot4,omitempty"`
	ATOTAL *int16 `json:"a_total,omitempty"`
}
