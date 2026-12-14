package models

import "time"

type PlayerMovement struct {
	Date             time.Time `json:"date"`
	Notes            string    `json:"notes"`
	TeamAbbreviation string    `json:"team_abbreviation"`
}

type PlayerTrade struct {
	TradeID          int64  `json:"trade_id"`
	TradeDate        string `json:"trade_date"`
	TeamNickname     string `json:"team_nickname"`
	TeamAbbreviation string `json:"team_abbreviation"`
}
