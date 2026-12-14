package models

import "strconv"

// RawPlayerAward is one award row as stored; PlayerAward is the grouped form
// returned by the API, with every season a player won that award.
type RawPlayerAward struct {
	AwardTitle      string `json:"award_title"`
	Season          string `json:"season"`
	AwardTeamNumber int32  `json:"award_team_number"`
}

type PlayerAward struct {
	AwardTitle string   `json:"award_title"`
	Seasons    []string `json:"season"`
	Category   string   `json:"category"` //regular season, postseason, olympics, etc
}

// PlayerSeasonAward is one award scoped to a single season. The season is
// implied by the request, so unlike PlayerAward it carries no season list.
type PlayerSeasonAward struct {
	AwardTitle string `json:"award_title"`
	Category   string `json:"category"`
	Season     string `json:"season"`

	// TeamNumber is 1, 2 or 3 for the tiered awards (All-NBA, All-Defensive,
	// All-Rookie) and omitted otherwise.
	TeamNumber *int16 `json:"team_number,omitempty"`
}

// awardKey rebuilds the lookup key used by AwardDisplayNames and
// AwardToCategory: the stored title with the team number appended, so
// ("All-NBA", 1) becomes "All-NBA1".
func awardKey(title string, teamNumber int16) string {
	if teamNumber == 0 {
		return title
	}
	return title + strconv.Itoa(int(teamNumber))
}

// AwardDisplayName returns the presentational name for a stored award title.
//
// The lookup tables cover only a handful of the titles actually present in
// player_awards, so an unmapped award falls back to the stored title rather
// than an empty string.
func AwardDisplayName(title string, teamNumber int16) string {
	if display, ok := AwardDisplayNames[awardKey(title, teamNumber)]; ok {
		return display
	}
	return title
}

// AwardCategory returns the grouping for a stored award title, defaulting to
// "Other" when the title is not in the table.
func AwardCategory(title string, teamNumber int16) string {
	if category, ok := AwardToCategory[awardKey(title, teamNumber)]; ok {
		return category
	}
	return "Other"
}

var AwardDisplayNames = map[string]string{
	//regular season individual
	"MVP":        "NBA Most Valuable Player",
	"FINALS MVP": "NBA Finals MVP",
	"DPOY":       "NBA Defensive Player of the Year",
	"MIP":        "NBA Most Improved Player",
	"ROY":        "NBA Rookie of the Year",
	"SMOY":       "NBA Sixth Man of the Year",

	//regular season teams

	"All-NBA1":       "1st Team All-NBA",
	"All-NBA2":       "2nd Team All-NBA",
	"All-NBA3":       "3rd Team All-NBA",
	"All-Defensive1": "1st Team All-Defensive",
	"All-Defensive2": "2nd Team All-Defensive",
	"All-Defensive3": "3rd Team All-Defensive",
	"All-Rookie1":    "1st Team All-Rookie",
	"All-Rookie2":    "2nd Team All-Rookie",

	//postseason

	"NBA Champion": "NBA Champion",
	"Finals MVP":   "NBA Finals MVP",

	//other
	"All-Star":                             "NBA All Star",
	"All-Star MVP":                         "NBA All Star MVP",
	"In-Season Tournament MVP":             "NBA IST MVP",
	"In-Season Tournament All-Tournament1": "NBA All-Tournament Team",
}

var AwardToCategory = map[string]string{
	//regular season individual
	"MVP":        "Regular Season",
	"FINALS MVP": "Regular Season",
	"DPOY":       "Regular Season",
	"MIP":        "Regular Season",
	"ROY":        "Regular Season",
	"SMOY":       "Regular Season",

	"All-NBA1":       "Regular Season",
	"All-NBA2":       "Regular Season",
	"All-NBA3":       "Regular Season",
	"All-Defensive1": "Regular Season",
	"All-Defensive2": "Regular Season",
	"All-Defensive3": "Regular Season",
	"All-Rookie1":    "Regular Season",
	"All-Rookie2":    "Regular Season",

	//postseason
	"NBA Champion": "Postseason",
	"Finals MVP":   "Postseason",

	//All Star
	"All-Star":     "All Star",
	"All-Star MVP": "All Star",

	// Olympics

	// In-Season Tournament
	"In-Season Tournament MVP":             "In-Season Tournament",
	"In-Season Tournament All-Tournament1": "In-Season Tournament",
}
