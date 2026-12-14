package espn

import (
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

type fakeESPN struct {
	server    *httptest.Server
	feedCalls int
	down      bool
}

func newFake(t *testing.T) (*fakeESPN, *Client, *time.Time) {
	t.Helper()
	f := &fakeESPN{}
	f.server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/feed":
			f.feedCalls++
			if f.down {
				w.WriteHeader(http.StatusBadGateway)
				return
			}
			fmt.Fprintf(w, `<rss><channel>
				<item><title><![CDATA[One]]></title><link>%[1]s/one</link><pubDate>Sat, 12 Dec 2026 20:29:38 EST</pubDate><guid>US-EN-1</guid></item>
				<item><title><![CDATA[Two]]></title><link>%[1]s/missing</link><pubDate>Fri, 11 Dec 2026 02:32:23 EST</pubDate><guid>US-EN-2</guid></item>
			</channel></rss>`, f.server.URL)
		case "/one":
			fmt.Fprint(w, `<meta property="og:image" content="https://img/a.jpg?w=1&amp;h=2"><script>{"datePublished":"2026-12-12T18:32:47Z"}</script>`)
		default:
			w.WriteHeader(http.StatusNotFound)
		}
	}))
	t.Cleanup(f.server.Close)

	now := time.Date(2026, 12, 12, 12, 0, 0, 0, time.UTC)
	c := NewClient()
	c.feedURL = f.server.URL + "/feed"
	c.now = func() time.Time { return now }
	return f, c, &now
}

func TestArticles_ResponseShape(t *testing.T) {
	f, c, _ := newFake(t)

	articles, err := c.Articles()
	if err != nil {
		t.Fatal(err)
	}
	got, _ := json.Marshal(articles)
	want := strings.ReplaceAll(`[`+
		`{"id":1,"title":"One","link":"BASE/one","published_at":"2026-12-12T18:32:47Z","source":"ESPN","image_url":"https://img/a.jpg?w=1\u0026h=2","is_featured":true,"is_active":false,"created_at":"0001-01-01T00:00:00Z"},`+
		`{"id":2,"title":"Two","link":"BASE/missing","published_at":"2026-12-11T07:32:23Z","source":"ESPN","image_url":"","is_featured":false,"is_active":false,"created_at":"0001-01-01T00:00:00Z"}]`,
		"BASE", f.server.URL)
	if string(got) != want {
		t.Errorf("got  %s\nwant %s", got, want)
	}
}

func TestArticles_CachedForTwoHours(t *testing.T) {
	f, c, now := newFake(t)

	for _, step := range []struct {
		after time.Duration
		calls int
	}{{0, 1}, {119 * time.Minute, 1}, {time.Minute, 2}} {
		*now = now.Add(step.after)
		if _, err := c.Articles(); err != nil {
			t.Fatal(err)
		}
		if f.feedCalls != step.calls {
			t.Fatalf("after +%s: %d feed calls, want %d", step.after, f.feedCalls, step.calls)
		}
	}
}

func TestArticles_ServesStaleWhenESPNFails(t *testing.T) {
	f, c, now := newFake(t)
	if _, err := c.Articles(); err != nil {
		t.Fatal(err)
	}

	f.down = true
	*now = now.Add(3 * time.Hour)
	for i := 0; i < 2; i++ {
		articles, err := c.Articles()
		if err != nil || len(articles) != 2 {
			t.Fatalf("got %d articles, err %v; want the cached 2", len(articles), err)
		}
	}
	if f.feedCalls != 2 {
		t.Errorf("%d feed calls, want 2: a failure should not be retried at once", f.feedCalls)
	}
}

func TestArticles_ErrorWithNothingCached(t *testing.T) {
	f, c, _ := newFake(t)
	f.down = true
	if _, err := c.Articles(); err == nil {
		t.Fatal("want an error")
	}
}
