package models

// TeamBoxStats is one team's totals for a game, summed from player_game_logs,
// so it also works for a game in progress.
type TeamBoxStats struct {
	TeamID          int64 `json:"team_id"`
	Points          int   `json:"points"`
	FieldGoalsMade  int   `json:"fgm"`
	FieldGoalsAtt   int   `json:"fga"`
	ThreesMade      int   `json:"fg3m"`
	ThreesAtt       int   `json:"fg3a"`
	FreeThrowsMade  int   `json:"ftm"`
	FreeThrowsAtt   int   `json:"fta"`
	OffensiveReb    int   `json:"oreb"`
	DefensiveReb    int   `json:"dreb"`
	Rebounds        int   `json:"reb"`
	Assists         int   `json:"ast"`
	Steals          int   `json:"stl"`
	Blocks          int   `json:"blk"`
	Turnovers       int   `json:"tov"`
	PersonalFouls   int   `json:"pf"`
	PlayersRecorded int   `json:"players_recorded"`
}

// TeamAdvancedStats is one team's row from team_stats_advanced. Fields are
// pointers because rows and individual metrics can be missing.
type TeamAdvancedStats struct {
	TeamID               int64    `json:"team_id"`
	OffensiveRating      *float64 `json:"offensive_rating,omitempty"`
	DefensiveRating      *float64 `json:"defensive_rating,omitempty"`
	NetRating            *float64 `json:"net_rating,omitempty"`
	AssistPercentage     *float64 `json:"assist_percentage,omitempty"`
	AssistToTurnover     *float64 `json:"assist_to_turnover,omitempty"`
	OffensiveRebPct      *float64 `json:"offensive_rebound_percentage,omitempty"`
	DefensiveRebPct      *float64 `json:"defensive_rebound_percentage,omitempty"`
	ReboundPct           *float64 `json:"rebound_percentage,omitempty"`
	TurnoverRatio        *float64 `json:"turnover_ratio,omitempty"`
	EffectiveFGPct       *float64 `json:"effective_field_goal_percentage,omitempty"`
	TrueShootingPct      *float64 `json:"true_shooting_percentage,omitempty"`
	Pace                 *float64 `json:"pace,omitempty"`
	Possessions          *float64 `json:"possessions,omitempty"`
	PlayerImpactEstimate *float64 `json:"pie,omitempty"`
}

// GameTeamStats is both teams' stats for one game. Box and advanced stats are
// independently nil when not recorded.
type GameTeamStats struct {
	GameID     int64 `json:"game_id"`
	HomeTeamID int64 `json:"home_team_id"`
	AwayTeamID int64 `json:"away_team_id"`
	// The official score, authoritative over the summed logs.
	HomeScore *int `json:"home_score,omitempty"`
	AwayScore *int `json:"away_score,omitempty"`
	// True when the summed logs don't match the official score, in which case
	// clients should present the totals as provisional.
	BoxStatsPartial bool               `json:"box_stats_partial"`
	Home            *TeamBoxStats      `json:"home,omitempty"`
	Away            *TeamBoxStats      `json:"away,omitempty"`
	HomeAdvanced    *TeamAdvancedStats `json:"home_advanced,omitempty"`
	AwayAdvanced    *TeamAdvancedStats `json:"away_advanced,omitempty"`
}

// HasBoxStats reports whether both sides have traditional totals.
func (g *GameTeamStats) HasBoxStats() bool {
	return g.Home != nil && g.Away != nil
}
