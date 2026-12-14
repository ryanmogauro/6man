package models

import "time"

// Standing is a full standings row for one team in one season.
type Standing struct {
	ID                  int       `json:"id"`
	TeamID              int       `json:"team_id"`
	SeasonID            int       `json:"season_id"`
	Conference          string    `json:"conference"`
	PlayoffRank         int       `json:"playoff_rank"`
	ConferenceRecord    string    `json:"conference_record"`
	Division            string    `json:"division"`
	DivisionRecord      string    `json:"division_record"`
	DivisionRank        int       `json:"division_rank"`
	Wins                int       `json:"wins"`
	Losses              int       `json:"losses"`
	HomeRecord          string    `json:"home_record"`
	RoadRecord          string    `json:"road_record"`
	ConferenceGamesBack string    `json:"conference_games_back"`
	DivisionGamesBack   string    `json:"division_games_back"`
	CreatedAt           time.Time `json:"created_at"`
	UpdatedAt           time.Time `json:"updated_at"`
	LastTen             string    `json:"last_ten"`
	// Team information
	Abbreviation string `json:"abbreviation"`
	Nickname     string `json:"nickname"`
}

// TeamStandings is the condensed form embedded in the team overview response.
// The overview returns a short slice of these — the team in context plus its
// nearest conference neighbours — so each row carries enough identity for a
// client to tell them apart.
type TeamStandings struct {
	TeamID       int64  `json:"team_id"`
	Abbreviation string `json:"abbreviation"`
	Nickname     string `json:"nickname"`

	Conference          string  `json:"conference"`
	Wins                int     `json:"wins"`
	Losses              int     `json:"losses"`
	PlayoffRank         int     `json:"playoff_rank"`
	ConferenceGamesBack float64 `json:"conference_games_back"`
	LastTen             string  `json:"last_ten"`
}

// LeagueStanding represents simplified league standings for all teams.
type LeagueStanding struct {
	TeamID              int64   `json:"team_id"`
	Nickname            string  `json:"nickname"`
	Abbreviation        string  `json:"abbreviation"`
	Wins                int     `json:"wins"`
	Losses              int     `json:"losses"`
	Conference          string  `json:"conference"`
	PlayoffRank         *int    `json:"playoff_rank"`
	ConferenceRecord    *string `json:"conference_record"`
	ConferenceGamesBack *string `json:"conference_games_back"`
	Division            *string `json:"division"`
	DivisionRank        *int    `json:"division_rank"`
	DivisionRecord      *string `json:"division_record"`
	DivisionGamesBack   *string `json:"division_games_back"`
	LastTen             *string `json:"last_ten"`
	HomeRecord          *string `json:"home_record"`
	RoadRecord          *string `json:"road_record"`
}

// GameTeamStandings pairs the two competing teams' standings for a game page.
type GameTeamStandings struct {
	HomeTeamStandings *TeamStandingsInfo `json:"home_team_standings,omitempty"`
	AwayTeamStandings *TeamStandingsInfo `json:"away_team_standings,omitempty"`
}

type TeamStandingsInfo struct {
	Conference          string `json:"conference"`
	PlayoffRank         int    `json:"playoff_rank"`
	Wins                int    `json:"wins"`
	Losses              int    `json:"losses"`
	LastTen             string `json:"last_ten"`
	ConferenceGamesBack string `json:"conference_games_back"`
}
