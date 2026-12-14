package models

type Team struct {
	ID           int64  `json:"team_id"`
	Abbreviation string `json:"abbreviation"`
	City         string `json:"city"`
	Conference   string `json:"conference"`
	Division     string `json:"division"`
	FullName     string `json:"full_name"`
	Nickname     string `json:"nickname"`
	FirstYear    int    `json:"first_year"`
	Arena        *Arena `json:"arenas"`
}
