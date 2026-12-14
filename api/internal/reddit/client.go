// Package reddit is a small client for the parts of the Reddit API this
// service consumes.
//
// Reddit no longer serves the anonymous www.reddit.com/r/<sub>/<sort>.json
// endpoints to API clients — they answer 403 with an HTML block page regardless
// of User-Agent. Everything here therefore goes through the app-only OAuth
// flow: exchange the client credentials for a bearer token, then call
// oauth.reddit.com. The JSON payload is identical to the old public endpoint.
package reddit

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"
)

const (
	defaultAuthURL = "https://www.reddit.com/api/v1/access_token"
	defaultAPIBase = "https://oauth.reddit.com"

	// Refresh this far ahead of expiry so a request in flight never carries a
	// token that expires mid-call. Reddit's app-only tokens last 24h.
	refreshMargin = 5 * time.Minute
)

// ErrMissingCredentials is returned by ConfigFromEnv when the Reddit
// environment variables are not set.
var ErrMissingCredentials = errors.New("reddit: REDDIT_CLIENT_ID and REDDIT_CLIENT_SECRET must be set")

// ErrInvalidOptions wraps every request-option validation failure so callers
// can map them to a 400 rather than treating them as an upstream fault.
var ErrInvalidOptions = errors.New("reddit: invalid request options")

type Config struct {
	ClientID     string
	ClientSecret string

	// UserAgent identifies the app to Reddit. Their API terms require a real,
	// unique value; generic or placeholder agents are throttled and blocked.
	UserAgent string

	// AuthURL and APIBaseURL default to Reddit's endpoints. Tests override them.
	AuthURL    string
	APIBaseURL string

	HTTPClient *http.Client
}

// ConfigFromEnv reads REDDIT_CLIENT_ID, REDDIT_CLIENT_SECRET and
// REDDIT_USER_AGENT.
func ConfigFromEnv() (Config, error) {
	cfg := Config{
		ClientID:     os.Getenv("REDDIT_CLIENT_ID"),
		ClientSecret: os.Getenv("REDDIT_CLIENT_SECRET"),
		UserAgent:    os.Getenv("REDDIT_USER_AGENT"),
	}
	if cfg.ClientID == "" || cfg.ClientSecret == "" {
		return Config{}, ErrMissingCredentials
	}
	return cfg, nil
}

type Client struct {
	clientID     string
	clientSecret string
	userAgent    string
	authURL      string
	apiBase      string
	httpClient   *http.Client

	// mu guards the cached token. It is held across the token fetch so that
	// concurrent callers wait for one refresh instead of stampeding Reddit with
	// a request each.
	mu        sync.Mutex
	token     string
	expiresAt time.Time
}

func New(cfg Config) (*Client, error) {
	if cfg.ClientID == "" || cfg.ClientSecret == "" {
		return nil, ErrMissingCredentials
	}
	if cfg.UserAgent == "" {
		return nil, errors.New("reddit: UserAgent is required by Reddit's API terms")
	}

	c := &Client{
		clientID:     cfg.ClientID,
		clientSecret: cfg.ClientSecret,
		userAgent:    cfg.UserAgent,
		authURL:      cfg.AuthURL,
		apiBase:      cfg.APIBaseURL,
		httpClient:   cfg.HTTPClient,
	}
	if c.authURL == "" {
		c.authURL = defaultAuthURL
	}
	if c.apiBase == "" {
		c.apiBase = defaultAPIBase
	}
	if c.httpClient == nil {
		c.httpClient = &http.Client{Timeout: 10 * time.Second}
	}
	return c, nil
}

type tokenResponse struct {
	AccessToken string `json:"access_token"`
	TokenType   string `json:"token_type"`
	ExpiresIn   int    `json:"expires_in"`
	Scope       string `json:"scope"`
	Error       string `json:"error"`
}

// accessToken returns a cached token, fetching a new one when absent or close
// to expiry.
func (c *Client) accessToken(ctx context.Context) (string, error) {
	c.mu.Lock()
	defer c.mu.Unlock()

	if c.token != "" && time.Now().Add(refreshMargin).Before(c.expiresAt) {
		return c.token, nil
	}

	form := url.Values{"grant_type": {"client_credentials"}}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, c.authURL, strings.NewReader(form.Encode()))
	if err != nil {
		return "", fmt.Errorf("reddit: build token request: %w", err)
	}
	req.SetBasicAuth(c.clientID, c.clientSecret)
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	req.Header.Set("User-Agent", c.userAgent)

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return "", fmt.Errorf("reddit: token request: %w", err)
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	if err != nil {
		return "", fmt.Errorf("reddit: read token response: %w", err)
	}

	if resp.StatusCode == http.StatusUnauthorized {
		return "", fmt.Errorf("reddit: credentials rejected (status %d) — check REDDIT_CLIENT_ID and REDDIT_CLIENT_SECRET", resp.StatusCode)
	}
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("reddit: token endpoint returned status %d", resp.StatusCode)
	}

	var tr tokenResponse
	if err := json.Unmarshal(body, &tr); err != nil {
		return "", fmt.Errorf("reddit: decode token response: %w", err)
	}
	if tr.Error != "" {
		return "", fmt.Errorf("reddit: token endpoint error: %s", tr.Error)
	}
	if tr.AccessToken == "" {
		return "", errors.New("reddit: token endpoint returned no access_token")
	}

	c.token = tr.AccessToken
	// Guard against a zero/absent expires_in so a bad response cannot pin a
	// token forever.
	ttl := time.Duration(tr.ExpiresIn) * time.Second
	if ttl <= 0 {
		ttl = time.Hour
	}
	c.expiresAt = time.Now().Add(ttl)

	return c.token, nil
}

// get performs an authenticated GET against the API, retrying once with a
// fresh token if the cached one is rejected.
func (c *Client) get(ctx context.Context, path string, query url.Values) ([]byte, error) {
	do := func() (*http.Response, error) {
		tok, err := c.accessToken(ctx)
		if err != nil {
			return nil, err
		}
		endpoint := c.apiBase + path
		if len(query) > 0 {
			endpoint += "?" + query.Encode()
		}
		req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
		if err != nil {
			return nil, fmt.Errorf("reddit: build request: %w", err)
		}
		req.Header.Set("Authorization", "bearer "+tok)
		req.Header.Set("User-Agent", c.userAgent)
		req.Header.Set("Accept", "application/json")
		return c.httpClient.Do(req)
	}

	resp, err := do()
	if err != nil {
		return nil, err
	}

	// A revoked or expired token reads as 401. Drop the cache and try once more.
	if resp.StatusCode == http.StatusUnauthorized {
		resp.Body.Close()
		c.invalidateToken()
		if resp, err = do(); err != nil {
			return nil, err
		}
	}
	defer resp.Body.Close()

	if resp.StatusCode == http.StatusTooManyRequests {
		return nil, fmt.Errorf("reddit: rate limited (status 429)")
	}
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("reddit: api status %d", resp.StatusCode)
	}

	return io.ReadAll(io.LimitReader(resp.Body, 8<<20))
}

func (c *Client) invalidateToken() {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.token = ""
	c.expiresAt = time.Time{}
}

// validTimeframes are the values Reddit accepts for the `t` parameter.
var validTimeframes = map[string]bool{
	"hour": true, "day": true, "week": true, "month": true, "year": true, "all": true,
}

// TopPostsOptions is validated before use; the values reach a URL, so they are
// never passed through unchecked.
type TopPostsOptions struct {
	Subreddit string
	Limit     int
	Timeframe string
}

func (o *TopPostsOptions) normalize() error {
	if o.Subreddit == "" {
		o.Subreddit = "nba"
	}
	for _, r := range o.Subreddit {
		if !(r == '_' || r == '-' || (r >= '0' && r <= '9') ||
			(r >= 'a' && r <= 'z') || (r >= 'A' && r <= 'Z')) {
			return fmt.Errorf("%w: subreddit %q", ErrInvalidOptions, o.Subreddit)
		}
	}
	if o.Limit == 0 {
		o.Limit = 25
	}
	if o.Limit < 1 || o.Limit > 100 {
		return fmt.Errorf("%w: limit must be between 1 and 100, got %d", ErrInvalidOptions, o.Limit)
	}
	if o.Timeframe == "" {
		o.Timeframe = "day"
	}
	if !validTimeframes[o.Timeframe] {
		return fmt.Errorf("%w: timeframe %q must be one of hour, day, week, month, year, all",
			ErrInvalidOptions, o.Timeframe)
	}
	return nil
}

// TopPosts returns the top posts of a subreddit over the given timeframe.
func (c *Client) TopPosts(ctx context.Context, opts TopPostsOptions) ([]Post, error) {
	if err := opts.normalize(); err != nil {
		return nil, err
	}

	body, err := c.get(ctx, "/r/"+opts.Subreddit+"/top", url.Values{
		"limit": {strconv.Itoa(opts.Limit)},
		"t":     {opts.Timeframe},
	})
	if err != nil {
		return nil, err
	}

	var listing Listing
	if err := json.Unmarshal(body, &listing); err != nil {
		return nil, fmt.Errorf("reddit: decode listing: %w", err)
	}

	posts := make([]Post, 0, len(listing.Data.Children))
	for _, child := range listing.Data.Children {
		posts = append(posts, child.Data)
	}
	return posts, nil
}
