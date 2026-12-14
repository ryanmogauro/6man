package models

type FranchiseLeader struct {
	StatCategory string `json:"stat_category"`
	PlayerID     int64  `json:"player_id"`
	PlayerName   string `json:"player_name"`
	StatTotal    int    `json:"stat_total"`
}
