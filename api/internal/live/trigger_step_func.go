package live

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"strconv"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/sfn"
	"github.com/aws/aws-sdk-go-v2/service/sfn/types"
)

// StepFunctionsClient wraps the AWS SFN client for testability.
type StepFunctionsClient struct {
	client          *sfn.Client
	stateMachineARN string
}

// NewStepFunctionsClient uses the default AWS credential chain.
func NewStepFunctionsClient(ctx context.Context, stateMachineARN string) (*StepFunctionsClient, error) {
	cfg, err := config.LoadDefaultConfig(ctx)
	if err != nil {
		return nil, fmt.Errorf("loading AWS config: %w", err)
	}

	return &StepFunctionsClient{
		client:          sfn.NewFromConfig(cfg),
		stateMachineARN: stateMachineARN,
	}, nil
}

// TriggerFinalizeWorkflow starts the finalize-game state machine for a game.
// Another scheduled job may trigger the same game; the execution name dedupes.
func (s *StepFunctionsClient) TriggerFinalizeWorkflow(ctx context.Context, gameID int) error {
	now := time.Now().UTC()

	input := map[string]interface{}{
		"game_id":      gameID,
		"season":       seasonForGame(gameID),
		"triggered_at": now.Format(time.RFC3339),
	}

	inputJSON, err := json.Marshal(input)
	if err != nil {
		return fmt.Errorf("marshaling input: %w", err)
	}

	// The name depends only on the game ID, so Step Functions rejects duplicate
	// triggers. Names are retained for 90 days; to re-run sooner, start the state
	// machine by hand under another name.
	executionName := fmt.Sprintf("finalize-game-%d", gameID)

	log.Printf("[sfn] triggering finalize workflow for game %d, execution: %s", gameID, executionName)

	_, err = s.client.StartExecution(ctx, &sfn.StartExecutionInput{
		StateMachineArn: aws.String(s.stateMachineARN),
		Name:            aws.String(executionName),
		Input:           aws.String(string(inputJSON)),
	})

	if err != nil {
		// Already triggered for this game.
		var alreadyExists *types.ExecutionAlreadyExists
		if errors.As(err, &alreadyExists) {
			log.Printf("[sfn] finalize workflow already running for game %d, skipping", gameID)
			return nil
		}
		return fmt.Errorf("starting execution: %w", err)
	}

	log.Printf("[sfn] finalize workflow triggered successfully for game %d", gameID)
	return nil
}

// seasonForGame derives the season from a game ID, whose second and third
// digits are the season's start year: 22600171 -> "2026-27".
func seasonForGame(gameID int) string {
	digits := fmt.Sprintf("%08d", gameID)
	yy, err := strconv.Atoi(digits[1:3])
	if err != nil {
		// Say nothing rather than guess a wrong season.
		log.Printf("[sfn] cannot read season from game id %d: %v", gameID, err)
		return ""
	}
	startYear := 2000 + yy
	if yy >= 90 {
		startYear = 1900 + yy
	}
	return fmt.Sprintf("%d-%02d", startYear, (startYear+1)%100)
}
