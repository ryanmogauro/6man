package models

import (
	"encoding/json"
	"reflect"
	"sort"
	"testing"
)

// jsonFieldNames returns the wire-level field names a struct serializes to,
// following the `json` tag and skipping omitted fields.
func jsonFieldNames(t *testing.T, v any) []string {
	t.Helper()
	rt := reflect.TypeOf(v)
	if rt.Kind() == reflect.Ptr {
		rt = rt.Elem()
	}
	var names []string
	var walk func(reflect.Type)
	walk = func(rt reflect.Type) {
		for i := 0; i < rt.NumField(); i++ {
			f := rt.Field(i)
			tag := f.Tag.Get("json")
			if tag == "-" {
				continue
			}
			if f.Anonymous && tag == "" {
				walk(f.Type) // embedded struct promotes its fields
				continue
			}
			name := tag
			for j, ch := range tag {
				if ch == ',' {
					name = tag[:j]
					break
				}
			}
			if name == "" {
				name = f.Name
			}
			names = append(names, name)
		}
	}
	walk(rt)
	sort.Strings(names)
	return names
}

// These are the field names clients already consume. Changing one is a breaking
// API change and should fail here first.
func TestJSONContract(t *testing.T) {
	cases := []struct {
		name  string
		value any
		want  []string
	}{
		{
			name:  "DraftPick",
			value: DraftPick{},
			want: []string{"abbreviation", "id", "organization", "overall_pick", "player_id",
				"player_name", "round_number", "round_pick", "season", "team_id"},
		},
		{
			name:  "TeamAward",
			value: TeamAward{},
			want:  []string{"award_type", "id", "team_abbreviation", "team_id", "year_awarded"},
		},
		{
			name:  "TeamCoach",
			value: TeamCoach{},
			want:  []string{"coach_name", "coach_type", "is_interim"},
		},
		{
			name:  "TeamDraftPick",
			value: TeamDraftPick{},
			want:  []string{"overall_pick", "player_id", "player_name", "round_number", "season"},
		},
		{
			name:  "RetiredJersey",
			value: RetiredJersey{},
			want:  []string{"number", "player_id", "player_name", "year"},
		},
		{
			name:  "Team",
			value: Team{},
			want: []string{"abbreviation", "arenas", "city", "conference", "division",
				"first_year", "full_name", "nickname", "team_id"},
		},
		{
			name:  "TeamSeasonConferenceRank",
			value: TeamSeasonConferenceRank{},
			want:  []string{"conf_rank", "season_id"},
		},
		{
			name:  "PlayerSearch",
			value: PlayerSearch{},
			want:  []string{"full_name", "player_id"},
		},
		{
			name:  "FranchiseLeader",
			value: FranchiseLeader{},
			want:  []string{"player_id", "player_name", "stat_category", "stat_total"},
		},
		{
			name:  "StatLeader",
			value: StatLeader{},
			want:  []string{"description", "full_name", "player_id", "rank", "team_abbr", "value"},
		},
		{
			name:  "PlayerStatRanking",
			value: PlayerStatRanking{},
			want:  []string{"full_name", "games_played", "player_id", "value"},
		},
		{
			name:  "TeamStatLeader",
			value: TeamStatLeader{},
			want: []string{"description", "rank", "team_abbr", "team_id",
				"team_name", "value"},
		},
		{
			name:  "TeamStatRanking",
			value: TeamStatRanking{},
			want: []string{"games_played", "team_abbr", "team_id", "team_name",
				"value"},
		},
		{
			name:  "PlayerSeasonStats",
			value: PlayerSeasonStats{},
			want: []string{"6man_games", "ast", "avg_6man_rating", "blk", "dreb", "fg3_pct",
				"fg_pct", "ft_pct", "gp", "gs", "min", "oreb", "pf", "pts", "reb",
				"season", "stl", "team_abbr", "turnover"},
		},
		{
			name:  "NextGame",
			value: NextGame{},
			want: []string{"away_score", "away_team_abbr", "away_team_id",
				"away_team_nickname", "clock", "description", "game_date", "game_id",
				"home_score", "home_team_abbr", "home_team_id", "home_team_nickname",
				"is_home", "is_live", "national_broadcaster", "period", "status"},
		},
		{
			// avg_6man_rating is spelled the same way here as in
			// PlayerSeasonStats above, so one client model decodes both.
			name:  "TeamTopPlayer",
			value: TeamTopPlayer{},
			want: []string{"apg", "avg_6man_rating", "full_name", "games_played",
				"player_id", "ppg", "rpg"},
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			got := jsonFieldNames(t, tc.value)
			if !reflect.DeepEqual(got, tc.want) {
				t.Errorf("JSON fields changed\n got: %v\nwant: %v", got, tc.want)
			}
		})
	}
}

// PlayerGameLogWithName embeds PlayerGameLog; the embedded fields must stay
// promoted to the top level rather than nesting under a key.
func TestPlayerGameLogWithName_PromotesEmbeddedFields(t *testing.T) {
	b, err := json.Marshal(PlayerGameLogWithName{})
	if err != nil {
		t.Fatalf("marshal: %v", err)
	}
	var out map[string]any
	if err := json.Unmarshal(b, &out); err != nil {
		t.Fatalf("unmarshal: %v", err)
	}
	for _, key := range []string{"player_name", "game_id", "player_id", "pts"} {
		if _, ok := out[key]; !ok {
			t.Errorf("expected promoted field %q at top level; got keys %v", key, out)
		}
	}
}

// A nil slice marshals to null and breaks clients that iterate the field. These
// are the response fields where the handlers deliberately guarantee [].
func TestNilSliceMarshalsToNull(t *testing.T) {
	var awards []TeamAward
	b, err := json.Marshal(awards)
	if err != nil {
		t.Fatalf("marshal: %v", err)
	}
	if string(b) != "null" {
		t.Fatalf("expected nil slice to marshal to null, got %s", b)
	}
	// ...which is why handlers must initialize before returning.
	if b, _ = json.Marshal([]TeamAward{}); string(b) != "[]" {
		t.Fatalf("expected empty slice to marshal to [], got %s", b)
	}
}

func TestNewsArticle_UnmarshalsBothTimeFormats(t *testing.T) {
	for _, in := range []string{
		`{"published_at":"2024-03-01T12:00:00Z","created_at":"2024-03-01T12:00:00Z"}`,
		`{"published_at":"2024-03-01T12:00:00","created_at":"2024-03-01T12:00:00"}`,
	} {
		var a NewsArticle
		if err := json.Unmarshal([]byte(in), &a); err != nil {
			t.Errorf("unmarshal %s: %v", in, err)
			continue
		}
		if a.PublishedAt.Year() != 2024 || a.PublishedAt.Month() != 3 {
			t.Errorf("published_at parsed to %v", a.PublishedAt)
		}
	}
}
