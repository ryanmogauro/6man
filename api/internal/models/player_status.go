package models

import "time"

// Injury and disciplinary history, plus the current-injury summary embedded in
// the player overview.

type PlayerInjury struct {
	Date  time.Time `json:"date"`
	Notes string    `json:"notes"`
}

type PlayerCurrentInjury struct {
	Status      string  `json:"status"`
	ReturnDate  *string `json:"return_date,omitempty"`
	Description *string `json:"description,omitempty"`
}

type PlayerDisciplinary struct {
	Date  string `json:"date"`
	Notes string `json:"notes"`
}
