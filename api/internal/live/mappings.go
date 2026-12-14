package live

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log"
	"strconv"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/s3"
)

// IDMappings translates BDL IDs (string keys) to internal IDs. It is read-only
// after loading.
type IDMappings struct {
	Teams   map[string]int    `json:"teams"`
	Players map[string]int    `json:"players"`
	Games   map[string]string `json:"games"`
}

// LoadMappingsFromS3 loads the three ID mapping files. Called once at startup.
func LoadMappingsFromS3(ctx context.Context, bucket string) (*IDMappings, error) {
	cfg, err := config.LoadDefaultConfig(ctx)
	if err != nil {
		return nil, fmt.Errorf("failed to load AWS config: %w", err)
	}

	client := s3.NewFromConfig(cfg)

	teams, err := fetchJSONFromS3[map[string]int](ctx, client, bucket, "team_id_mapping.json")
	if err != nil {
		return nil, fmt.Errorf("failed to load team mappings: %w", err)
	}
	log.Printf("[mappings] loaded %d team mappings", len(teams))

	players, err := fetchJSONFromS3[map[string]int](ctx, client, bucket, "player_id_mapping.json")
	if err != nil {
		return nil, fmt.Errorf("failed to load player mappings: %w", err)
	}
	log.Printf("[mappings] loaded %d player mappings", len(players))

	games, err := fetchJSONFromS3[map[string]string](ctx, client, bucket, "game_id_mapping.json")
	if err != nil {
		return nil, fmt.Errorf("failed to load game mappings: %w", err)
	}
	log.Printf("[mappings] loaded %d game mappings", len(games))

	return &IDMappings{
		Teams:   teams,
		Players: players,
		Games:   games,
	}, nil
}

// TeamID falls back to the BDL ID if no mapping exists.
func (m *IDMappings) TeamID(bdlID int) int {
	if mapped, ok := m.Teams[fmt.Sprintf("%d", bdlID)]; ok {
		return mapped
	}
	return bdlID
}

// PlayerID returns 0 if no mapping exists; callers skip those players.
func (m *IDMappings) PlayerID(bdlID int) int {
	return m.Players[fmt.Sprintf("%d", bdlID)]
}

// GameID falls back to the BDL ID if no mapping exists.
func (m *IDMappings) GameID(bdlID int) int {
	if mapped, ok := m.Games[fmt.Sprintf("%d", bdlID)]; ok {
		if v, err := strconv.Atoi(mapped); err == nil {
			return v
		}
	}
	return bdlID
}

func fetchJSONFromS3[T any](ctx context.Context, client *s3.Client, bucket, key string) (T, error) {
	var zero T

	out, err := client.GetObject(ctx, &s3.GetObjectInput{
		Bucket: aws.String(bucket),
		Key:    aws.String(key),
	})
	if err != nil {
		return zero, fmt.Errorf("s3 GetObject %s: %w", key, err)
	}
	defer out.Body.Close()

	data, err := io.ReadAll(out.Body)
	if err != nil {
		return zero, fmt.Errorf("reading body of %s: %w", key, err)
	}

	var result T
	if err := json.Unmarshal(data, &result); err != nil {
		return zero, fmt.Errorf("unmarshaling %s: %w", key, err)
	}

	return result, nil
}
