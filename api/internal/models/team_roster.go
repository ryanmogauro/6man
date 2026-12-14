package models

type TeamRosterPlayer struct {
	SeasonID    int     `json:"season_id"`
	PlayerID    int64   `json:"player_id"`
	FullName    string  `json:"full_name"`
	BirthDate   string  `json:"birth_date"`
	Position    string  `json:"position"`
	Jersey      *int16  `json:"jersey,omitempty"`
	CountryName *string `json:"country_name,omitempty"`
	CountryISO2 *string `json:"country_iso2,omitempty"`
}
