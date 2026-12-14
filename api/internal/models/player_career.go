package models

import "time"

// Career-spanning aggregates and standout games.

// PlayerCareerHigh represents a player's career high in a specific stat
type PlayerCareerHigh struct {
	StatName     string    `json:"stat_name"`
	CareerHigh   int16     `json:"career_high"`
	GameDate     time.Time `json:"game_date"`
	GameID       int64     `json:"game_id"`
	HomeTeamAbbr string    `json:"home_team_abbr"`
	AwayTeamAbbr string    `json:"away_team_abbr"`
}

// PlayerTopPerformance represents a player's top performance game
type PlayerTopPerformance struct {
	GameID           int64     `json:"game_id"`
	GameDate         time.Time `json:"game_date"`
	HomeTeamAbbr     string    `json:"home_team_abbr"`
	AwayTeamAbbr     string    `json:"away_team_abbr"`
	HomeTeamScore    *int16    `json:"home_team_score"`
	AwayTeamScore    *int16    `json:"away_team_score"`
	Pts              *int16    `json:"pts"`
	Ast              *int16    `json:"ast"`
	Reb              *int16    `json:"reb"`
	Stl              *int16    `json:"stl"`
	Blk              *int16    `json:"blk"`
	PerformanceScore int       `json:"performance_score"`
	Min              *int16    `json:"min"`
	FGM              *int16    `json:"fgm"`
	FGA              *int16    `json:"fga"`
	FGPct            *float64  `json:"fg_pct"`
	FG3M             *int16    `json:"fg3m"`
	FG3A             *int16    `json:"fg3a"`
	FG3Pct           *float64  `json:"fg3_pct"`
	FTM              *int16    `json:"ftm"`
	FTA              *int16    `json:"fta"`
	FTPct            *float64  `json:"ft_pct"`
	OReb             *int16    `json:"oreb"`
	DReb             *int16    `json:"dreb"`
	Tov              *int16    `json:"tov"`
	PF               *int16    `json:"pf"`
	WL               *string   `json:"wl"`
	Starter          *bool     `json:"starter"`

	// SixManRating is the computed game rating (2.0-10.0) from
	// player_game_ratings, and the order the performances are ranked in. Never
	// null: an unrated game cannot rank, so it is left out of the list.
	SixManRating float64 `json:"6man_rating"`
}

// PlayerCareerTotals represents a player's career total statistics
type PlayerCareerTotals struct {
	PlayerID         int64    `json:"player_id"`
	SeasonsPlayed    int      `json:"seasons_played"`
	TotalTeamSeasons int      `json:"total_team_seasons"`
	TotalGP          int      `json:"total_gp"`
	TotalGS          *int     `json:"total_gs"`
	TotalMin         *int     `json:"total_min"`
	TotalPts         *int     `json:"total_pts"`
	TotalReb         *int     `json:"total_reb"`
	TotalAst         *int     `json:"total_ast"`
	TotalStl         *int     `json:"total_stl"`
	TotalBlk         *int     `json:"total_blk"`
	TotalTov         *int     `json:"total_tov"`
	TotalPF          *int     `json:"total_pf"`
	TotalOReb        *int     `json:"total_oreb"`
	TotalDReb        *int     `json:"total_dreb"`
	CareerPPG        *float64 `json:"career_ppg"`
	CareerRPG        *float64 `json:"career_rpg"`
	CareerAPG        *float64 `json:"career_apg"`
	CareerSPG        *float64 `json:"career_spg"`
	CareerBPG        *float64 `json:"career_bpg"`
}
