package models

type GameMetadata struct {
	Attendance      *int    `json:"attendance,omitempty"`
	NationalNetwork *string `json:"national_network,omitempty"`
	DateString      *string `json:"date_string,omitempty"`
	Referees        *string `json:"refereess,omitempty"`
	HighlightLink   *string `json:"highlight_link,omitempty"`
	ArenaName       *string `json:"arena_name,omitempty"`
	ArenaCity       *string `json:"arena_city,omitempty"`
	ArenaState      *string `json:"arena_state,omitempty"`
	ArenaCapacity   *int    `json:"arena_capacity,omitempty"`
	YearOpened      *int    `json:"year_opened,omitempty"`
	YearClosed      *int    `json:"year_closed,omitempty"`
	Address         *string `json:"address,omitempty"`
}
