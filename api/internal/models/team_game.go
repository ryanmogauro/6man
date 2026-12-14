package models

import "time"

// TeamGame is the compact game record used in team overviews.
type TeamGame struct {
	GameDate         time.Time `json:"game_date"`
	GameID           int64     `json:"game_id"`
	HomeTeamID       int64     `json:"home_team_id"`
	AwayTeamID       int64     `json:"away_team_id"`
	HomeScore        *int16    `json:"home_score"`
	AwayScore        *int16    `json:"away_score"`
	HomeTeamAbbr     string    `json:"home_team_abbr"`
	AwayTeamAbbr     string    `json:"away_team_abbr"`
	HomeTeamNickname string    `json:"home_team_nickname"`
	AwayTeamNickname string    `json:"away_team_nickname"`
}

// TeamSeasonGame is the fuller record used by the team schedule endpoint.
type TeamSeasonGame struct {
	GameID       int64     `json:"game_id"`
	GameDate     time.Time `json:"game_date"`
	HomeTeamID   int64     `json:"home_team_id"`
	AwayTeamID   int64     `json:"away_team_id"`
	HomeScore    *int16    `json:"home_score"`
	AwayScore    *int16    `json:"away_score"`
	Period       *string   `json:"period"`
	HomeTeamName string    `json:"home_team_name"`
	AwayTeamName string    `json:"away_team_name"`
	HomeTeamAbbr string    `json:"home_team_abbr"`
	AwayTeamAbbr string    `json:"away_team_abbr"`
	Status       string    `json:"status"`
	Clock        *string   `json:"clock"`
	SeasonID     int       `json:"season_id"`

	// Description labels special games — "NBA Cup Group Play", "Play-In
	// Tournament (8 vs 7)". Null for ordinary regular-season games, which is most
	// of them.
	Description *string `json:"description"`
}

type TeamSeasonConferenceRank struct {
	SeasonID int `json:"season_id"`
	ConfRank int `json:"conf_rank"`
}
