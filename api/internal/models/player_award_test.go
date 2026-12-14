package models

import "testing"

// The lookup tables are keyed on abbreviations ("All-NBA1", "MVP") while
// player_awards stores full titles ("NBA Most Valuable Player"). Only a handful
// of the stored titles are mapped, so an unmapped award must fall back to its
// stored title rather than rendering blank.
func TestAwardDisplayName(t *testing.T) {
	tests := []struct {
		name       string
		title      string
		teamNumber int16
		want       string
	}{
		{"mapped tiered award", "All-NBA", 1, "1st Team All-NBA"},
		{"mapped tiered award, second team", "All-NBA", 2, "2nd Team All-NBA"},
		{"mapped untiered award", "NBA Champion", 0, "NBA Champion"},
		{"unmapped falls back to stored title", "NBA Most Valuable Player", 0, "NBA Most Valuable Player"},
		{"unmapped tiered falls back", "All-Defensive Team", 1, "All-Defensive Team"},
		{"unmapped all-star falls back", "NBA All-Star", 0, "NBA All-Star"},
		{"unknown title falls back", "Some Future Award", 0, "Some Future Award"},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := AwardDisplayName(tc.title, tc.teamNumber); got != tc.want {
				t.Errorf("AwardDisplayName(%q, %d) = %q, want %q", tc.title, tc.teamNumber, got, tc.want)
			}
		})
	}
}

// A blank display name is the specific failure this guards against: it would
// render an empty row in the UI.
func TestAwardDisplayName_IsNeverEmptyForANonEmptyTitle(t *testing.T) {
	titles := []string{
		"NBA All-Star", "NBA Champion", "All-NBA", "All-Rookie Team",
		"All-Defensive Team", "Olympic Gold Medal", "Hall of Fame Inductee",
		"NBA Sixth Man of the Year", "NBA Rookie of the Year",
	}
	for _, title := range titles {
		for _, n := range []int16{0, 1, 2, 3} {
			if got := AwardDisplayName(title, n); got == "" {
				t.Errorf("AwardDisplayName(%q, %d) returned an empty string", title, n)
			}
		}
	}
}

func TestAwardCategory(t *testing.T) {
	tests := []struct {
		title      string
		teamNumber int16
		want       string
	}{
		{"All-NBA", 1, "Regular Season"},
		{"NBA Champion", 0, "Postseason"},
		{"All-Star", 0, "All Star"},
		{"NBA Most Valuable Player", 0, "Other"}, // unmapped
		{"Olympic Gold Medal", 0, "Other"},       // unmapped
		{"Totally Unknown Award", 0, "Other"},    // unmapped
	}
	for _, tc := range tests {
		t.Run(tc.title, func(t *testing.T) {
			if got := AwardCategory(tc.title, tc.teamNumber); got != tc.want {
				t.Errorf("AwardCategory(%q, %d) = %q, want %q", tc.title, tc.teamNumber, got, tc.want)
			}
		})
	}
}

func TestAwardCategory_IsNeverEmpty(t *testing.T) {
	if got := AwardCategory("Anything At All", 0); got == "" {
		t.Error("AwardCategory returned an empty string; expected a default")
	}
}

// awardKey composes the lookup key the existing awards endpoint already builds
// by appending the team number to the title.
func TestAwardKey(t *testing.T) {
	if got := awardKey("All-NBA", 1); got != "All-NBA1" {
		t.Errorf("awardKey = %q, want All-NBA1", got)
	}
	if got := awardKey("NBA Champion", 0); got != "NBA Champion" {
		t.Errorf("awardKey with no team number = %q, want the bare title", got)
	}
}
