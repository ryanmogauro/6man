package models

type Arena struct {
	ID         int64  `json:"arena_id"`
	Name       string `json:"arena_name"`
	City       string `json:"city"`
	State      string `json:"state"`
	Capacity   int    `json:"capacity"`
	YearOpened int    `json:"year_opened"`
	Address    string `json:"address"`
}
