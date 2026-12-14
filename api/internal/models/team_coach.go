package models

type TeamCoach struct {
	CoachName string `json:"coach_name"`
	IsInterim bool   `json:"is_interim"`
	CoachType string `json:"coach_type"`
}
