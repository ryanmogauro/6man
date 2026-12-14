package live

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log"
	"net/http"
	"strconv"
	"strings"
	"time"
)

const (
	bdlOddsURL       = "https://api.balldontlie.io/v2/odds"
	oddsPollInterval = 20 * time.Second
)

// vendorPriority lists preferred odds vendors, most preferred first.
var vendorPriority = []string{"draftkings", "fanduel", "betmgm", "caesars"}

// OddsPoller fetches odds on a slower cadence than box scores.
type OddsPoller struct {
	apiKey string
	hub    *Hub
	client *http.Client
}

// NewOddsPoller creates an OddsPoller. hub must be non-nil.
func NewOddsPoller(apiKey string, hub *Hub) *OddsPoller {
	return &OddsPoller{
		apiKey: apiKey,
		hub:    hub,
		client: &http.Client{Timeout: 10 * time.Second},
	}
}

// Run polls until ctx is cancelled.
func (p *OddsPoller) Run(ctx context.Context) {
	ticker := time.NewTicker(oddsPollInterval)
	defer ticker.Stop()

	log.Println("[odds_poller] started, polling every", oddsPollInterval)

	for {
		select {
		case <-ctx.Done():
			log.Println("[odds_poller] stopped")
			return
		case <-ticker.C:
			odds, err := p.fetchAndSelect(ctx)
			if err != nil {
				log.Printf("[odds_poller] error: %v", err)
				continue
			}

			if len(odds) == 0 {
				continue
			}

			select {
			case p.hub.oddsUpdates <- odds:
			default:
				log.Println("[odds_poller] hub channel full, dropping tick")
			}
		}
	}
}

// fetchAndSelect returns one MappedOdds per game, from the preferred vendor.
func (p *OddsPoller) fetchAndSelect(ctx context.Context) ([]MappedOdds, error) {
	today := time.Now().UTC().Format("2006-01-02")

	allEntries, err := p.fetchAllPages(ctx, today)
	if err != nil {
		return nil, err
	}

	if len(allEntries) == 0 {
		return nil, nil
	}

	byGame := make(map[int][]BDLOddsEntry)
	for _, e := range allEntries {
		byGame[e.GameID] = append(byGame[e.GameID], e)
	}

	result := make([]MappedOdds, 0, len(byGame))
	for gameID, entries := range byGame {
		selected := selectBestVendor(entries)
		if selected == nil {
			continue
		}

		odds := MappedOdds{BDLGameID: gameID}

		if selected.SpreadHomeValue != nil {
			if v, err := strconv.ParseFloat(*selected.SpreadHomeValue, 64); err == nil {
				abs := v
				if abs < 0 {
					abs = -abs
				}
				odds.Spread = &abs
			}
		}

		if selected.TotalValue != nil {
			if v, err := strconv.ParseFloat(*selected.TotalValue, 64); err == nil {
				odds.Total = &v
			}
		}

		odds.MoneylineAway = selected.MoneylineAwayOdds
		odds.MoneylineHome = selected.MoneylineHomeOdds

		result = append(result, odds)
	}

	log.Printf("[odds_poller] fetched odds for %d games", len(result))
	return result, nil
}

// fetchAllPages follows BDL's cursor pagination.
func (p *OddsPoller) fetchAllPages(ctx context.Context, date string) ([]BDLOddsEntry, error) {
	var all []BDLOddsEntry
	var cursor *int

	for {
		url := fmt.Sprintf("%s?dates[]=%s&per_page=100", bdlOddsURL, date)
		if cursor != nil {
			url = fmt.Sprintf("%s&cursor=%d", url, *cursor)
		}

		req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
		if err != nil {
			return nil, fmt.Errorf("building request: %w", err)
		}
		req.Header.Set("Authorization", p.apiKey)

		resp, err := p.client.Do(req)
		if err != nil {
			return nil, fmt.Errorf("http request: %w", err)
		}

		body, _ := io.ReadAll(resp.Body)
		resp.Body.Close()

		if resp.StatusCode != http.StatusOK {
			return nil, fmt.Errorf("BDL odds returned %d: %s", resp.StatusCode, string(body))
		}

		var result BDLOddsResponse
		if err := json.Unmarshal(body, &result); err != nil {
			return nil, fmt.Errorf("decoding odds response: %w", err)
		}

		all = append(all, result.Data...)

		if result.Meta.NextCursor == nil {
			break
		}
		cursor = result.Meta.NextCursor
	}

	return all, nil
}

// selectBestVendor returns the highest-priority vendor's entry, or the first.
func selectBestVendor(entries []BDLOddsEntry) *BDLOddsEntry {
	for _, preferred := range vendorPriority {
		for i := range entries {
			if strings.ToLower(entries[i].Vendor) == preferred {
				return &entries[i]
			}
		}
	}
	if len(entries) > 0 {
		return &entries[0]
	}
	return nil
}
