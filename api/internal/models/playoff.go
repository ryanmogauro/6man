package models

import "time"

type PlayoffSeries struct {
	SeriesID           int64         `json:"seriesId"`
	SeriesDesc         string        `json:"seriesDesc"`
	HighSeedNbr        int           `json:"highSeedNbr"`
	HighSeedAbbr       string        `json:"highSeedAbbr"`
	HighSeedName       string        `json:"highSeedName"`
	HighSeedConf       string        `json:"highSeedConf"`
	HighSeedSeriesWins int           `json:"highSeedSeriesWins"`
	LowSeedNbr         int           `json:"lowSeedNbr"`
	LowSeedAbbr        string        `json:"lowSeedAbbr"`
	LowSeedName        string        `json:"lowSeedName"`
	LowSeedConf        string        `json:"lowSeedConf"`
	LowSeedSeriesWins  int           `json:"lowSeedSeriesWins"`
	GameOneDate        time.Time     `json:"game_one_date"`
	Games              []PlayoffGame `json:"games"`
}

type PlayoffGame struct {
	GameID        int64     `json:"game_id"`
	GameDate      time.Time `json:"game_date"`
	GameNum       int       `json:"game_num"`
	GameStatus    string    `json:"game_status"`
	Period        *int      `json:"period"`
	Clock         *string   `json:"clock"`
	HomeTeamID    int64     `json:"home_team_id"`
	HomeTeamScore int       `json:"home_team_score"`
	HomeTeamName  string    `json:"home_team_name"`
	AwayTeamID    int64     `json:"away_team_id"`
	AwayTeamScore int       `json:"away_team_score"`
	AwayTeamName  string    `json:"away_team_name"`
}
