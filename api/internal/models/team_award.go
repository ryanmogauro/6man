package models

type TeamAward struct {
	ID               int64  `json:"id"`
	TeamID           string `json:"team_id"`
	TeamAbbreviation string `json:"team_abbreviation"`
	YearAwarded      int    `json:"year_awarded"`
	AwardType        string `json:"award_type"`
}
