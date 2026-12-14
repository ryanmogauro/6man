package models

// Per-season aggregates for a player.

type PlayerSeasonStats struct {
	Season          int      `json:"season"`
	TeamAbbr        string   `json:"team_abbr"`
	GP              int      `json:"gp"`
	GS              *int     `json:"gs"`
	Min             float64  `json:"min"`
	Pts             float64  `json:"pts"`
	Reb             float64  `json:"reb"`
	Ast             float64  `json:"ast"`
	Stl             float64  `json:"stl"`
	Blk             float64  `json:"blk"`
	Turnover        float64  `json:"turnover"`
	FGPct           *float64 `json:"fg_pct"`
	FG3Pct          *float64 `json:"fg3_pct"`
	FTPct           *float64 `json:"ft_pct"`
	OReb            float64  `json:"oreb"`
	DReb            float64  `json:"dreb"`
	PF              float64  `json:"pf"`
	AvgSixManRating *float64 `json:"avg_6man_rating"`
	SixManGames     int      `json:"6man_games"`
}

type PlayerSeasonOverview struct {
	MostRecentSeason int                   `json:"most_recent_season"`
	GameLogs         []PlayerSeasonGameLog `json:"game_logs"`
	Stats            *PlayerSeasonStats    `json:"stats"`
	AvailableSeasons []int                 `json:"available_seasons"`
}

type PlayerRecentSeason struct {
	SeasonID        int64   `json:"season_id"`
	GamesPlayed     int32   `json:"games_played"`
	PointsPerGame   float32 `json:"points_per_game"`
	AssistsPerGame  float32 `json:"assists_per_game"`
	ReboundsPerGame float32 `json:"rebounds_per_game"`
}

// PlayerTopSeason represents a player's season statistics ranked by fantasy points
type PlayerTopSeason struct {
	PlayerID         int64    `json:"player_id"`
	SeasonID         int16    `json:"season_id"`
	TeamAbbreviation string   `json:"team_abbreviation"`
	PlayerAge        *float64 `json:"player_age"`
	GP               int16    `json:"gp"`
	GS               *int16   `json:"gs"`
	MPG              *float64 `json:"mpg"`
	FGPct            *float64 `json:"fg_pct"`
	FG3Pct           *float64 `json:"fg3_pct"`
	FTPct            *float64 `json:"ft_pct"`
	ORPG             *float64 `json:"orpg"`
	DRPG             *float64 `json:"drpg"`
	RPG              *float64 `json:"rpg"`
	APG              *float64 `json:"apg"`
	SPG              *float64 `json:"spg"`
	BPG              *float64 `json:"bpg"`
	TOPG             *float64 `json:"topg"`
	PFPG             *float64 `json:"pfpg"`
	PPG              *float64 `json:"ppg"`
	FantasyPPG       *float64 `json:"fantasy_ppg"`
}
