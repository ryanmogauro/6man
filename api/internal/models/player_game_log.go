package models

import (
	"time"
)

type PlayerGameLog struct {
	GameID                 int64    `json:"game_id"`
	PlayerID               int64    `json:"player_id"`
	TeamID                 int64    `json:"team_id"`
	Min                    *int16   `json:"min"`
	FGM                    *int16   `json:"fgm"`
	FGA                    *int16   `json:"fga"`
	FGPct                  *float64 `json:"fg_pct"`
	FG3M                   *int16   `json:"fg3m"`
	FG3A                   *int16   `json:"fg3a"`
	FG3Pct                 *float64 `json:"fg3_pct"`
	FTM                    *int16   `json:"ftm"`
	FTA                    *int16   `json:"fta"`
	FTPct                  *float64 `json:"ft_pct"`
	OReb                   *int16   `json:"oreb"`
	DReb                   *int16   `json:"dreb"`
	Reb                    *int16   `json:"reb"`
	Ast                    *int16   `json:"ast"`
	Stl                    *int16   `json:"stl"`
	Blk                    *int16   `json:"blk"`
	Tov                    *int16   `json:"tov"`
	PF                     *int16   `json:"pf"`
	Pts                    *int16   `json:"pts"`
	PlusMinus              *int16   `json:"plus_minus"`
	WL                     *string  `json:"wl"`
	Starter                *bool    `json:"starter"`
	TrueShootingPercentage *float64 `json:"true_shooting_percentage"`
	UsagePercentage        *float64 `json:"usage_percentage"`
	PIE                    *float64 `json:"pie"`
	NetRating              *float64 `json:"net_rating"`
	OffensiveRating        *float64 `json:"offensive_rating"`
	DefensiveRating        *float64 `json:"defensive_rating"`
	Pace                   *float64 `json:"pace"`

	// SixManRating is the computed game rating (2.0-10.0) from
	// player_game_ratings. Null when the game is unrated, or when the endpoint
	// that produced this log does not load ratings.
	SixManRating *float64 `json:"6man_rating"`

	// IsStarter comes from game_starters, which is more reliable than the Starter
	// column. StartPosition may be null for a starter.
	IsStarter     bool    `json:"is_starter"`
	StartPosition *string `json:"start_position"`
}

type PlayerGameLogWithName struct {
	PlayerGameLog
	PlayerName string `json:"player_name"`
}

// PlayerLastFiveGames represents the simplified last 5 games data
type PlayerLastFiveGames struct {
	GameDate     time.Time `json:"game_date"`
	OpponentAbbr string    `json:"opponent_abbr"`
	IsHomeTeam   bool      `json:"is_home_team"`
	Min          *int16    `json:"min"`
	Pts          *int16    `json:"pts"`
	Reb          *int16    `json:"reb"`
	Ast          *int16    `json:"ast"`
	PlusMinus    *int16    `json:"plus_minus"`
}

// PlayerSeasonGameLog is a game log enriched with both teams' naming and score.
type PlayerSeasonGameLog struct {
	PlayerID             int64     `json:"player_id"`
	GameID               int64     `json:"game_id"`
	GameDate             time.Time `json:"game_date"`
	SeasonID             int16     `json:"season_id"`
	PlayerTeamAbbr       *string   `json:"player_team_abbr"`
	PlayerTeamNickname   *string   `json:"player_team_nickname"`
	PlayerTeamScore      *int16    `json:"player_team_score"`
	OpposingTeamAbbr     *string   `json:"opposing_team_abbr"`
	OpposingTeamNickname *string   `json:"opposing_team_nickname"`
	OpposingTeamScore    *int16    `json:"opposing_team_score"`
	Min                  *int16    `json:"min"`
	FGM                  *int16    `json:"fgm"`
	FGA                  *int16    `json:"fga"`
	FGPct                *float64  `json:"fg_pct"`
	FG3M                 *int16    `json:"fg3m"`
	FG3A                 *int16    `json:"fg3a"`
	FG3Pct               *float64  `json:"fg3_pct"`
	FTM                  *int16    `json:"ftm"`
	FTA                  *int16    `json:"fta"`
	FTPct                *float64  `json:"ft_pct"`
	OReb                 *int16    `json:"oreb"`
	DReb                 *int16    `json:"dreb"`
	Reb                  *int16    `json:"reb"`
	Ast                  *int16    `json:"ast"`
	Stl                  *int16    `json:"stl"`
	Blk                  *int16    `json:"blk"`
	Tov                  *int16    `json:"tov"`
	PF                   *int16    `json:"pf"`
	Pts                  *int16    `json:"pts"`
	PlusMinus            *int16    `json:"plus_minus"`

	// SixManRating is the computed game rating (2.0-10.0), null if unrated.
	SixManRating *float64 `json:"6man_rating"`
}
