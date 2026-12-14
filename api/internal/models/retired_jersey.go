package models

type RetiredJersey struct {
	PlayerID   *int64 `json:"player_id"`
	PlayerName string `json:"player_name"`
	Year       int    `json:"year"`
	Number     string `json:"number"`
}
