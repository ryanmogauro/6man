package models

import "time"

// NextGame is the single game a team overview leads with: the game in progress
// if the team is playing one, otherwise the next game on its schedule.
//
// Status is carried through from games.status unchanged ("Live", "Upcoming")
// rather than normalized, so a client that already branches on that column
// elsewhere sees the same spelling here. IsLive restates it as the boolean the
// caller actually branches on.
type NextGame struct {
	GameID   int64     `json:"game_id"`
	GameDate time.Time `json:"game_date"`
	Status   string    `json:"status"`
	IsLive   bool      `json:"is_live"`

	// IsHome saves every caller re-deriving the fixture by comparing the
	// requested team against the two ids below.
	IsHome bool `json:"is_home"`

	HomeTeamID       int64  `json:"home_team_id"`
	AwayTeamID       int64  `json:"away_team_id"`
	HomeTeamAbbr     string `json:"home_team_abbr"`
	AwayTeamAbbr     string `json:"away_team_abbr"`
	HomeTeamNickname string `json:"home_team_nickname"`
	AwayTeamNickname string `json:"away_team_nickname"`

	// Scores, period and clock are null until a game is under way.
	HomeScore *int16  `json:"home_score"`
	AwayScore *int16  `json:"away_score"`
	Period    *int16  `json:"period"`
	Clock     *string `json:"clock"`

	NationalBroadcaster *string `json:"national_broadcaster"`

	// Description labels special games — "NBA Cup Group Play", "Play-In
	// Tournament (8 vs 7)". Null for an ordinary regular-season game.
	Description *string `json:"description"`
}

// TeamTopPlayer is one of a team's leading players by average 6man rating for
// a season, with the per-game averages over the same set of games.
type TeamTopPlayer struct {
	PlayerID int64  `json:"player_id"`
	FullName string `json:"full_name"`

	// GamesPlayed is the sample behind the averages. No minimum is applied, so
	// clients can use it to flag small samples.
	GamesPlayed int `json:"games_played"`

	AvgSixManRating float64 `json:"avg_6man_rating"`
	PPG             float64 `json:"ppg"`
	APG             float64 `json:"apg"`
	RPG             float64 `json:"rpg"`
}
