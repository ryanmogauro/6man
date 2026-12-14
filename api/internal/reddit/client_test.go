package reddit

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

// fakeReddit stands in for both the token endpoint and the API so the tests
// never touch the network.
type fakeReddit struct {
	tokenCalls atomic.Int32
	apiCalls   atomic.Int32

	expiresIn    int
	tokenStatus  int
	apiStatus    int
	apiBody      string
	tokenBody    string
	failFirstAPI bool // answer 401 once, to exercise the refresh-and-retry path

	mu           sync.Mutex
	lastAuth     string
	lastUA       string
	lastAPIQuery string
	issued       []string
}

func newFakeReddit() *fakeReddit {
	return &fakeReddit{
		expiresIn:   3600,
		tokenStatus: http.StatusOK,
		apiStatus:   http.StatusOK,
		apiBody:     `{"data":{"children":[]}}`,
	}
}

func (f *fakeReddit) server(t *testing.T) *httptest.Server {
	t.Helper()
	mux := http.NewServeMux()

	mux.HandleFunc("/api/v1/access_token", func(w http.ResponseWriter, r *http.Request) {
		n := f.tokenCalls.Add(1)
		f.mu.Lock()
		f.lastAuth = r.Header.Get("Authorization")
		f.lastUA = r.Header.Get("User-Agent")
		f.mu.Unlock()

		if f.tokenStatus != http.StatusOK {
			w.WriteHeader(f.tokenStatus)
			_, _ = w.Write([]byte(f.tokenBody))
			return
		}
		tok := fmt.Sprintf("token-%d", n)
		f.mu.Lock()
		f.issued = append(f.issued, tok)
		f.mu.Unlock()
		w.Header().Set("Content-Type", "application/json")
		fmt.Fprintf(w, `{"access_token":%q,"token_type":"bearer","expires_in":%d,"scope":"*"}`, tok, f.expiresIn)
	})

	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		n := f.apiCalls.Add(1)
		f.mu.Lock()
		f.lastUA = r.Header.Get("User-Agent")
		f.lastAuth = r.Header.Get("Authorization")
		f.lastAPIQuery = r.URL.RawQuery
		f.mu.Unlock()

		if f.failFirstAPI && n == 1 {
			w.WriteHeader(http.StatusUnauthorized)
			return
		}
		if f.apiStatus != http.StatusOK {
			w.WriteHeader(f.apiStatus)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(f.apiBody))
	})

	srv := httptest.NewServer(mux)
	t.Cleanup(srv.Close)
	return srv
}

func newTestClient(t *testing.T, f *fakeReddit) *Client {
	t.Helper()
	srv := f.server(t)
	c, err := New(Config{
		ClientID:     "id",
		ClientSecret: "secret",
		UserAgent:    "test:bird:1.0 (by /u/test)",
		AuthURL:      srv.URL + "/api/v1/access_token",
		APIBaseURL:   srv.URL,
		HTTPClient:   srv.Client(),
	})
	if err != nil {
		t.Fatalf("New: %v", err)
	}
	return c
}

func TestNew_RequiresCredentials(t *testing.T) {
	if _, err := New(Config{UserAgent: "ua"}); !errors.Is(err, ErrMissingCredentials) {
		t.Errorf("got %v, want ErrMissingCredentials", err)
	}
	if _, err := New(Config{ClientID: "a", ClientSecret: "b"}); err == nil {
		t.Error("expected an error when UserAgent is empty")
	}
}

func TestConfigFromEnv(t *testing.T) {
	t.Run("missing credentials", func(t *testing.T) {
		t.Setenv("REDDIT_CLIENT_ID", "")
		t.Setenv("REDDIT_CLIENT_SECRET", "")
		if _, err := ConfigFromEnv(); !errors.Is(err, ErrMissingCredentials) {
			t.Errorf("got %v, want ErrMissingCredentials", err)
		}
	})
	t.Run("reads all three variables", func(t *testing.T) {
		t.Setenv("REDDIT_CLIENT_ID", "cid")
		t.Setenv("REDDIT_CLIENT_SECRET", "csecret")
		t.Setenv("REDDIT_USER_AGENT", "web:app:1.0 (by /u/x)")
		cfg, err := ConfigFromEnv()
		if err != nil {
			t.Fatalf("ConfigFromEnv: %v", err)
		}
		if cfg.ClientID != "cid" || cfg.ClientSecret != "csecret" || cfg.UserAgent != "web:app:1.0 (by /u/x)" {
			t.Errorf("unexpected config %+v", cfg)
		}
	})
}

// Requests carry a bearer token, obtained with basic auth over the credentials.
func TestTopPosts_AuthenticatesWithBearerToken(t *testing.T) {
	f := newFakeReddit()
	c := newTestClient(t, f)

	if _, err := c.TopPosts(context.Background(), TopPostsOptions{}); err != nil {
		t.Fatalf("TopPosts: %v", err)
	}

	f.mu.Lock()
	defer f.mu.Unlock()
	if f.lastAuth != "bearer token-1" {
		t.Errorf("API Authorization = %q, want %q", f.lastAuth, "bearer token-1")
	}
	if f.lastUA == "" {
		t.Error("User-Agent was not sent; Reddit requires one")
	}
}

// Tokens last 24h. Fetching one per request would be both slow and a good way
// to get rate limited.
func TestTopPosts_ReusesCachedToken(t *testing.T) {
	f := newFakeReddit()
	c := newTestClient(t, f)

	for i := 0; i < 5; i++ {
		if _, err := c.TopPosts(context.Background(), TopPostsOptions{}); err != nil {
			t.Fatalf("call %d: %v", i, err)
		}
	}

	if got := f.tokenCalls.Load(); got != 1 {
		t.Errorf("token endpoint hit %d times, want 1", got)
	}
	if got := f.apiCalls.Load(); got != 5 {
		t.Errorf("api hit %d times, want 5", got)
	}
}

func TestTopPosts_RefreshesTokenNearExpiry(t *testing.T) {
	f := newFakeReddit()
	f.expiresIn = 60 // inside the 5-minute refresh margin, so never reusable
	c := newTestClient(t, f)

	for i := 0; i < 3; i++ {
		if _, err := c.TopPosts(context.Background(), TopPostsOptions{}); err != nil {
			t.Fatalf("call %d: %v", i, err)
		}
	}
	if got := f.tokenCalls.Load(); got != 3 {
		t.Errorf("token endpoint hit %d times, want 3 (one per call near expiry)", got)
	}
}

// A token revoked server-side shows up as a 401 mid-flight; the client should
// discard it, fetch a new one, and retry once rather than surfacing an error.
func TestTopPosts_RetriesOnceAfterUnauthorized(t *testing.T) {
	f := newFakeReddit()
	f.failFirstAPI = true
	c := newTestClient(t, f)

	if _, err := c.TopPosts(context.Background(), TopPostsOptions{}); err != nil {
		t.Fatalf("TopPosts: %v", err)
	}
	if got := f.tokenCalls.Load(); got != 2 {
		t.Errorf("token endpoint hit %d times, want 2 (initial + refresh)", got)
	}
	if got := f.apiCalls.Load(); got != 2 {
		t.Errorf("api hit %d times, want 2 (original + retry)", got)
	}
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.lastAuth != "bearer token-2" {
		t.Errorf("retry used %q, want the refreshed token", f.lastAuth)
	}
}

// Concurrent callers must share one refresh rather than stampeding the token
// endpoint — that is exactly the behaviour Reddit rate limits.
func TestAccessToken_ConcurrentCallersShareOneFetch(t *testing.T) {
	f := newFakeReddit()
	c := newTestClient(t, f)

	var wg sync.WaitGroup
	for i := 0; i < 20; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			if _, err := c.TopPosts(context.Background(), TopPostsOptions{}); err != nil {
				t.Errorf("TopPosts: %v", err)
			}
		}()
	}
	wg.Wait()

	if got := f.tokenCalls.Load(); got != 1 {
		t.Errorf("token endpoint hit %d times under concurrency, want 1", got)
	}
}

func TestAccessToken_BadCredentialsAreReported(t *testing.T) {
	f := newFakeReddit()
	f.tokenStatus = http.StatusUnauthorized
	c := newTestClient(t, f)

	_, err := c.TopPosts(context.Background(), TopPostsOptions{})
	if err == nil {
		t.Fatal("expected an error for rejected credentials")
	}
	if !strings.Contains(err.Error(), "credentials rejected") {
		t.Errorf("error %q should name the cause so it is actionable", err)
	}
}

// A zero expires_in must not pin a token forever.
func TestAccessToken_ZeroExpiryFallsBackToOneHour(t *testing.T) {
	f := newFakeReddit()
	f.expiresIn = 0
	c := newTestClient(t, f)

	if _, err := c.TopPosts(context.Background(), TopPostsOptions{}); err != nil {
		t.Fatalf("TopPosts: %v", err)
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.expiresAt.IsZero() || time.Until(c.expiresAt) > 2*time.Hour {
		t.Errorf("expiry %v is not the 1h fallback", c.expiresAt)
	}
}

func TestTopPosts_ValidatesOptions(t *testing.T) {
	tests := []struct {
		name string
		opts TopPostsOptions
		bad  bool
	}{
		{"defaults are valid", TopPostsOptions{}, false},
		{"limit 100 ok", TopPostsOptions{Limit: 100}, false},
		{"limit 101 rejected", TopPostsOptions{Limit: 101}, true},
		{"negative limit rejected", TopPostsOptions{Limit: -1}, true},
		{"unknown timeframe rejected", TopPostsOptions{Timeframe: "fortnight"}, true},
		{"all timeframe ok", TopPostsOptions{Timeframe: "all"}, false},
		// The subreddit reaches a URL path; anything that could escape it is refused.
		{"path traversal rejected", TopPostsOptions{Subreddit: "../../admin"}, true},
		{"query injection rejected", TopPostsOptions{Subreddit: "nba?after=x"}, true},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			f := newFakeReddit()
			c := newTestClient(t, f)
			_, err := c.TopPosts(context.Background(), tc.opts)
			if tc.bad {
				if !errors.Is(err, ErrInvalidOptions) {
					t.Errorf("got %v, want ErrInvalidOptions", err)
				}
				if f.apiCalls.Load() != 0 {
					t.Error("invalid options still reached the network")
				}
				return
			}
			if err != nil {
				t.Errorf("unexpected error: %v", err)
			}
		})
	}
}

func TestTopPosts_SendsLimitAndTimeframe(t *testing.T) {
	f := newFakeReddit()
	c := newTestClient(t, f)

	if _, err := c.TopPosts(context.Background(), TopPostsOptions{Limit: 7, Timeframe: "week"}); err != nil {
		t.Fatalf("TopPosts: %v", err)
	}
	f.mu.Lock()
	defer f.mu.Unlock()
	if !strings.Contains(f.lastAPIQuery, "limit=7") || !strings.Contains(f.lastAPIQuery, "t=week") {
		t.Errorf("query = %q, want limit=7 and t=week", f.lastAPIQuery)
	}
}

func TestTopPosts_DecodesListing(t *testing.T) {
	f := newFakeReddit()
	f.apiBody = `{"data":{"children":[
		{"data":{"id":"a1","title":"Dirk hits the jumper","ups":2414,"num_comments":180,
		         "preview":{"images":[{"source":{"url":"https://i.redd.it/x.jpg?a=1&amp;b=2"}}]}}},
		{"data":{"id":"a2","title":"No image here","ups":10}}
	]}}`
	c := newTestClient(t, f)

	posts, err := c.TopPosts(context.Background(), TopPostsOptions{})
	if err != nil {
		t.Fatalf("TopPosts: %v", err)
	}
	if len(posts) != 2 {
		t.Fatalf("got %d posts, want 2", len(posts))
	}
	if posts[0].Title != "Dirk hits the jumper" || posts[0].Ups != 2414 {
		t.Errorf("post 0 decoded as %+v", posts[0])
	}
	// Reddit HTML-escapes preview URLs; they must be unescaped or the image 404s.
	if got := posts[0].BestImageURL(); got != "https://i.redd.it/x.jpg?a=1&b=2" {
		t.Errorf("image URL = %q, want the unescaped form", got)
	}
	if got := posts[1].BestImageURL(); got != "" {
		t.Errorf("post without media returned image %q, want empty", got)
	}
}

func TestTopPosts_UpstreamErrorsSurface(t *testing.T) {
	for _, status := range []int{http.StatusForbidden, http.StatusTooManyRequests, http.StatusInternalServerError} {
		t.Run(http.StatusText(status), func(t *testing.T) {
			f := newFakeReddit()
			f.apiStatus = status
			c := newTestClient(t, f)
			if _, err := c.TopPosts(context.Background(), TopPostsOptions{}); err == nil {
				t.Errorf("status %d did not produce an error", status)
			}
		})
	}
}

func TestTopPosts_RespectsContextCancellation(t *testing.T) {
	f := newFakeReddit()
	c := newTestClient(t, f)

	ctx, cancel := context.WithCancel(context.Background())
	cancel()

	if _, err := c.TopPosts(ctx, TopPostsOptions{}); err == nil {
		t.Error("expected an error from a cancelled context")
	}
}
