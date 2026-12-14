package models

import "time"

type Game struct {
	GameID     int64     `json:"game_id"`
	SeasonID   int       `json:"season_id"`
	SeasonType int16     `json:"season_type"` // 1 = Regular, 2 = Play-In, 3 = Playoffs
	GameDate   time.Time `json:"game_date"`
	HomeTeamID int32     `json:"home_team_id"`
	AwayTeamID int32     `json:"away_team_id"`
	HomeScore  int16     `json:"home_score"`
	AwayScore  int16     `json:"away_score"`
	ArenaID    *int16    `json:"arena_id,omitempty"`
	Period     *int16    `json:"period,omitempty"`
	Clock      *string   `json:"clock,omitempty"`
	Status     string    `json:"status"`
	UpdatedAt  time.Time `json:"updated_at"`
}

// GameWithTeams denormalizes team naming and records onto a game row.
type GameWithTeams struct {
	GameID     int64     `json:"game_id"`
	SeasonID   int       `json:"season_id"`
	SeasonType int16     `json:"season_type"` // 1 = Regular, 2 = Play-In, 3 = Playoffs
	GameDate   time.Time `json:"game_date"`
	HomeTeamID int32     `json:"home_team_id"`
	AwayTeamID int32     `json:"away_team_id"`
	HomeScore  *int16    `json:"home_score,omitempty"`
	AwayScore  *int16    `json:"away_score,omitempty"`
	ArenaID    *int16    `json:"arena_id,omitempty"`
	Period     *int16    `json:"period,omitempty"`
	Clock      *string   `json:"clock,omitempty"`
	Status     string    `json:"status"`
	Network    *string   `json:"national_broadcaster"`
	UpdatedAt  time.Time `json:"updated_at"`
	// Team information
	HomeTeamAbbreviation string `json:"home_team_abbreviation"`
	AwayTeamAbbreviation string `json:"away_team_abbreviation"`
	HomeTeamNickname     string `json:"home_team_nickname"`
	AwayTeamNickname     string `json:"away_team_nickname"`
	// Team records
	HomeTeamRecord string `json:"home_team_record,omitempty"`
	AwayTeamRecord string `json:"away_team_record,omitempty"`

	// Description labels special games — "NBA Cup Group Play", "Play-In
	// Tournament (8 vs 7)". SeriesScoreText carries the series state for
	// playoff games. Both are null for ordinary regular-season games.
	Description     *string `json:"description"`
	SeriesScoreText *string `json:"series_score_text"`
}

type GameWithMetadata struct {
	Game
	Metadata *GameMetadata `json:"metadata,omitempty"`
}

type DetailedGame struct {
	Game       Game
	LineScores GameLineScores
	Scorebox   *Scorebox
	HomeTeam   Team
	AwayTeam   Team
}

type ExpectedStarter struct {
	PlayerID int64  `json:"player_id"`
	Position string `json:"position"`
	LastName string `json:"last_name"`
	Jersey   *int16 `json:"jersey"`
	TeamID   int64  `json:"team_id"`
}
