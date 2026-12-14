package models

// Country and College are shared lookup records embedded in player payloads.

type Country struct {
	ID     int64  `json:"country_id"`
	Name   string `json:"iso2"`
	Alpha3 string `json:"alpha3"`
}

type College struct {
	ID        int64  `json:"college_id"`
	Name      string `json:"name"`
	IsCollege bool   `json:"is_college"`
}
