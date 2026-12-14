package models

type Player struct {
	ID            int64    `json:"player_id"`
	FirstName     string   `json:"first_name"`
	LastName      string   `json:"last_name"`
	FullName      *string  `json:"full_name"`
	Position      *string  `json:"position"`
	BirthDate     *string  `json:"birth_date"`
	HeightCM      *float64 `json:"height_cm"`
	WeightKG      *float64 `json:"weight_kg"`
	CountryID     *int16   `json:"country_id"`
	CollegeID     *int32   `json:"college_id"`
	DebutSeasonID *int16   `json:"debut_season_id"`
	FinalSeasonID *int16   `json:"final_season_id"`
	Active        *string  `json:"active"`
	Jersey        *int64   `json:"jersey"`
	DraftYear     *int32   `json:"draft_year"`
	DraftNumber   *int16   `json:"draft_number"`
	DraftRound    *string  `json:"draft_round"`
	InstaHandle   *string  `json:"insta_handle"`
	Country       *Country `json:"countries"`
	College       *College `json:"colleges"`
}

// PlayerSearch is the minimal projection returned by list and search endpoints.
type PlayerSearch struct {
	PlayerID int64  `json:"player_id"`
	FullName string `json:"full_name"`
}

type PlayerCurrentTeam struct {
	TeamID           int64  `json:"team_id"`
	TeamAbbreviation string `json:"team_abbreviation"`
	TeamNickname     string `json:"team_nickname"`
}

type PlayerGameShotChart struct {
	Period           int8    `json:"period"`
	MinutesRemaining int8    `json:"minutes_remaining"`
	SecondsRemaining int8    `json:"seconds_remaining"`
	ShotDistance     float32 `json:"shot_distance"`
	LocX             float32 `json:"loc_x"`
	LocyY            float32 `json:"loc_y"`
	ShotMadeFlag     int8    `json:"shot_made_flag"`
}
