package models

import "errors"

type StatLeader struct {
	PlayerID    int64   `json:"player_id"`
	FullName    string  `json:"full_name"`
	TeamAbbr    *string `json:"team_abbr,omitempty"`
	Description string  `json:"description"`
	Value       string  `json:"value"`
	Rank        int     `json:"rank"`
}

type PlayerStatRanking struct {
	PlayerID    int64   `json:"player_id"`
	FullName    string  `json:"full_name"`
	GamesPlayed int     `json:"games_played"`
	Value       float64 `json:"value"`
}

var ErrUnknownTeamStat = errors.New("unknown team stat")

type TeamStatLeader struct {
	TeamID      int64  `json:"team_id"`
	TeamName    string `json:"team_name"`
	TeamAbbr    string `json:"team_abbr"`
	Description string `json:"description"`
	Value       string `json:"value"`
	Rank        int    `json:"rank"`
}

type TeamStatRanking struct {
	TeamID      int64   `json:"team_id"`
	TeamName    string  `json:"team_name"`
	TeamAbbr    string  `json:"team_abbr"`
	GamesPlayed int     `json:"games_played"`
	Value       float64 `json:"value"`
}
