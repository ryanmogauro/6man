package models

import "time"

type PregameOdds struct {
	Spread        float64 `json:"spread"`
	Total         float64 `json:"total"`
	MoneylineAway int16   `json:"moneyline_away"`
	MoneyLineHome int16   `json:"moneyline_home"`
}

type LiveOdds struct {
	Spread        *float64   `json:"spread,omitempty"`
	Total         *float64   `json:"total,omitempty"`
	MoneylineAway *int       `json:"moneyline_away,omitempty"`
	MoneylineHome *int       `json:"moneyline_home,omitempty"`
	UpdatedAt     *time.Time `json:"updated_at,omitempty"`
}
