package models

// DraftPick is a league-wide draft selection, joined to the drafting team.
type DraftPick struct {
	ID           int64  `json:"id"`
	PlayerID     *int64 `json:"player_id"`
	Season       string `json:"season"`
	RoundNumber  int16  `json:"round_number"`
	RoundPick    int16  `json:"round_pick"`
	OverallPick  int16  `json:"overall_pick"`
	TeamID       string `json:"team_id"`
	PlayerName   string `json:"player_name"`
	Abbreviation string `json:"abbreviation"`

	// Organization is the college or club the player came from; may be null.
	Organization *string `json:"organization"`
}

// TeamDraftPick is the narrower projection used by a single team's draft history.
type TeamDraftPick struct {
	PlayerID    *int64 `json:"player_id"`
	PlayerName  string `json:"player_name"`
	RoundNumber int16  `json:"round_number"`
	OverallPick int16  `json:"overall_pick"`
	Season      string `json:"season"`
}
