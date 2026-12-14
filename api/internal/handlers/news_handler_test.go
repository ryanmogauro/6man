package handlers

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"testing"

	"github.com/gin-gonic/gin"
	"github.com/ryanmogauro/6man/api/internal/reddit"
)

type fakeRedditClient struct {
	posts    []reddit.Post
	err      error
	gotOpts  []reddit.TopPostsOptions
	callable bool
}

func (f *fakeRedditClient) TopPosts(_ context.Context, opts reddit.TopPostsOptions) ([]reddit.Post, error) {
	f.callable = true
	f.gotOpts = append(f.gotOpts, opts)
	return f.posts, f.err
}

var _ RedditClient = (*fakeRedditClient)(nil)

func newNewsRouter(rc RedditClient) *gin.Engine {
	h := NewNewsHandler(nil, nil, rc)
	r := gin.New()
	r.GET("/news/reddit", h.GetTopNBA)
	return r
}

// With no credentials configured the server still starts; the endpoint reports
// that it is unavailable rather than 500-ing or panicking on a nil client.
func TestGetTopNBA_UnconfiguredReturns503(t *testing.T) {
	rec := doGET(t, newNewsRouter(nil), "/news/reddit")
	if rec.Code != http.StatusServiceUnavailable {
		t.Fatalf("got status %d, want 503", rec.Code)
	}
}

func TestGetTopNBA_ReturnsPosts(t *testing.T) {
	rc := &fakeRedditClient{posts: []reddit.Post{
		{ID: "a1", Title: "Dirk hits the jumper", Ups: 2414, NumComments: 180,
			Thumbnail: "https://b.thumbs.redditmedia.com/x.jpg"},
	}}
	rec := doGET(t, newNewsRouter(rc), "/news/reddit")
	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200; body: %s", rec.Code, rec.Body.String())
	}

	// The response must stay a top-level array — the iOS client decodes [RedditPost].
	var posts []struct {
		ID       string `json:"id"`
		Title    string `json:"title"`
		Ups      int    `json:"ups"`
		ImageURL string `json:"image_url"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &posts); err != nil {
		t.Fatalf("response is not a JSON array: %v; body: %s", err, rec.Body.String())
	}
	if len(posts) != 1 || posts[0].ID != "a1" || posts[0].Ups != 2414 {
		t.Fatalf("unexpected posts: %+v", posts)
	}
	if posts[0].ImageURL == "" {
		t.Error("expected the thumbnail to be used as the image fallback")
	}
}

func TestGetTopNBA_EmptyIsArrayNotNull(t *testing.T) {
	rec := doGET(t, newNewsRouter(&fakeRedditClient{}), "/news/reddit")
	if rec.Code != http.StatusOK {
		t.Fatalf("got status %d, want 200", rec.Code)
	}
	if rec.Body.String() != "[]" {
		t.Errorf("body = %s, want []", rec.Body.String())
	}
}

func TestGetTopNBA_DefaultsAndQueryParams(t *testing.T) {
	tests := []struct {
		name          string
		path          string
		wantLimit     int
		wantTimeframe string
	}{
		{"defaults", "/news/reddit", 25, "day"},
		{"explicit", "/news/reddit?limit=10&t=week", 10, "week"},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			rc := &fakeRedditClient{}
			if rec := doGET(t, newNewsRouter(rc), tc.path); rec.Code != http.StatusOK {
				t.Fatalf("got status %d, want 200", rec.Code)
			}
			if len(rc.gotOpts) != 1 {
				t.Fatalf("client called %d times, want 1", len(rc.gotOpts))
			}
			got := rc.gotOpts[0]
			if got.Limit != tc.wantLimit || got.Timeframe != tc.wantTimeframe {
				t.Errorf("opts = %+v, want limit=%d timeframe=%s", got, tc.wantLimit, tc.wantTimeframe)
			}
			if got.Subreddit != "nba" {
				t.Errorf("subreddit = %q, want nba", got.Subreddit)
			}
		})
	}
}

func TestGetTopNBA_NonNumericLimitIs400(t *testing.T) {
	rc := &fakeRedditClient{}
	rec := doGET(t, newNewsRouter(rc), "/news/reddit?limit=lots")
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("got status %d, want 400", rec.Code)
	}
	if rc.callable {
		t.Error("a malformed limit still reached the Reddit client")
	}
}

// Bad input maps to 400, upstream failure to 502.
func TestGetTopNBA_ErrorMapping(t *testing.T) {
	tests := []struct {
		name string
		err  error
		want int
	}{
		{"invalid options are the caller's fault", reddit.ErrInvalidOptions, http.StatusBadRequest},
		{"upstream failure is a gateway error", errors.New("reddit: api status 403"), http.StatusBadGateway},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			rec := doGET(t, newNewsRouter(&fakeRedditClient{err: tc.err}), "/news/reddit")
			if rec.Code != tc.want {
				t.Errorf("got status %d, want %d", rec.Code, tc.want)
			}
		})
	}
}

// Upstream error text can name internal hosts and tokens; it must not be echoed
// to clients.
func TestGetTopNBA_DoesNotLeakUpstreamErrorText(t *testing.T) {
	secret := "reddit: token endpoint error: bad_secret_abc123"
	rec := doGET(t, newNewsRouter(&fakeRedditClient{err: errors.New(secret)}), "/news/reddit")
	if rec.Code != http.StatusBadGateway {
		t.Fatalf("got status %d, want 502", rec.Code)
	}
	if body := rec.Body.String(); contains(body, "bad_secret_abc123") {
		t.Errorf("response leaked upstream error detail: %s", body)
	}
}

func contains(haystack, needle string) bool {
	return len(haystack) >= len(needle) && (func() bool {
		for i := 0; i+len(needle) <= len(haystack); i++ {
			if haystack[i:i+len(needle)] == needle {
				return true
			}
		}
		return false
	})()
}
