// Package espn serves ESPN's NBA RSS feed as news articles.
package espn

import (
	"context"
	"encoding/xml"
	"fmt"
	"html"
	"io"
	"log"
	"net/http"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/ryanmogauro/6man/api/internal/models"
)

const (
	feedURL = "https://www.espn.com/espn/rss/nba/news"

	cacheTTL = 2 * time.Hour
	// retryAfter spaces out attempts while ESPN is failing and stale articles
	// are being served.
	retryAfter     = 5 * time.Minute
	refreshTimeout = 20 * time.Second
	pageWorkers    = 6
	maxBodyBytes   = 2 << 20
)

var (
	ogImage       = regexp.MustCompile(`<meta[^>]+property="og:image"[^>]+content="([^"]+)"`)
	datePublished = regexp.MustCompile(`"datePublished"\s*:\s*"([^"]+)"`)
)

type feed struct {
	Items []item `xml:"channel>item"`
}

type item struct {
	Title   string `xml:"title"`
	Link    string `xml:"link"`
	PubDate string `xml:"pubDate"`
	GUID    string `xml:"guid"`
}

// Client fetches the feed and keeps the result in memory for cacheTTL.
type Client struct {
	http    *http.Client
	feedURL string
	now     func() time.Time

	// mu is held across a refresh, so requests arriving together cause one
	// fetch between them.
	mu       sync.Mutex
	articles []models.NewsArticle
	expires  time.Time
}

func NewClient() *Client {
	return &Client{
		http:    &http.Client{Timeout: 8 * time.Second},
		feedURL: feedURL,
		now:     time.Now,
	}
}

// Articles returns the feed's stories in feed order, the first one featured.
// If a refresh fails, the previous articles are served.
func (c *Client) Articles() ([]models.NewsArticle, error) {
	c.mu.Lock()
	defer c.mu.Unlock()

	if c.articles != nil && c.now().Before(c.expires) {
		return c.articles, nil
	}

	// Not the request's context: the result is shared, so one caller hanging up
	// must not cancel it.
	ctx, cancel := context.WithTimeout(context.Background(), refreshTimeout)
	defer cancel()

	articles, err := c.fetch(ctx)
	if err != nil {
		if c.articles == nil {
			return nil, err
		}
		log.Printf("[espn] refresh failed, serving cached articles: %v", err)
		c.expires = c.now().Add(retryAfter)
		return c.articles, nil
	}

	c.articles = articles
	c.expires = c.now().Add(cacheTTL)
	return c.articles, nil
}

func (c *Client) fetch(ctx context.Context) ([]models.NewsArticle, error) {
	body, err := c.get(ctx, c.feedURL)
	if err != nil {
		return nil, fmt.Errorf("espn feed: %w", err)
	}

	var f feed
	if err := xml.Unmarshal(body, &f); err != nil {
		return nil, fmt.Errorf("espn feed: %w", err)
	}

	articles := make([]models.NewsArticle, 0, len(f.Items))
	for _, it := range f.Items {
		// The guid looks like "US-EN-50761975".
		guid := strings.TrimSpace(it.GUID)
		id, err := strconv.ParseInt(guid[strings.LastIndex(guid, "-")+1:], 10, 64)
		if err != nil {
			log.Printf("[espn] skipping item with unreadable guid %q", guid)
			continue
		}
		// The iOS client requires image_url, so it is sent even when empty.
		image := ""
		articles = append(articles, models.NewsArticle{
			ID:          id,
			Title:       strings.TrimSpace(it.Title),
			Link:        strings.TrimSpace(it.Link),
			PublishedAt: parsePubDate(it.PubDate),
			Source:      "ESPN",
			ImageURL:    &image,
		})
	}
	if len(articles) == 0 {
		return nil, fmt.Errorf("espn feed: no articles")
	}
	articles[0].IsFeatured = true

	c.addPageDetails(ctx, articles)
	return articles, nil
}

// addPageDetails reads each article's page for what the feed lacks: an image,
// and a publish time (the feed often stamps many items with its own build
// time). A page that cannot be read leaves the article as the feed had it.
func (c *Client) addPageDetails(ctx context.Context, articles []models.NewsArticle) {
	var wg sync.WaitGroup
	slots := make(chan struct{}, pageWorkers)

	for i := range articles {
		wg.Add(1)
		slots <- struct{}{}
		go func(a *models.NewsArticle) {
			defer wg.Done()
			defer func() { <-slots }()

			page, err := c.get(ctx, a.Link)
			if err != nil {
				log.Printf("[espn] article %d page: %v", a.ID, err)
				return
			}
			if m := ogImage.FindSubmatch(page); m != nil {
				*a.ImageURL = html.UnescapeString(string(m[1]))
			}
			if m := datePublished.FindSubmatch(page); m != nil {
				if t, err := time.Parse(time.RFC3339, string(m[1])); err == nil {
					a.PublishedAt = t.UTC().Truncate(time.Second)
				}
			}
		}(&articles[i])
	}
	wg.Wait()
}

func (c *Client) get(ctx context.Context, url string) ([]byte, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
	if err != nil {
		return nil, err
	}
	resp, err := c.http.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("status %d", resp.StatusCode)
	}
	return io.ReadAll(io.LimitReader(resp.Body, maxBodyBytes))
}

// parsePubDate reads dates such as "Sat, 12 Dec 2026 20:29:38 EST". The zone
// name is swapped for its offset first: time.Parse reads "EST" as UTC on a
// machine whose local zone does not define it.
func parsePubDate(s string) time.Time {
	s = strings.NewReplacer("EST", "-0500", "EDT", "-0400", "GMT", "+0000").Replace(strings.TrimSpace(s))
	t, err := time.Parse("Mon, 2 Jan 2006 15:04:05 -0700", s)
	if err != nil {
		log.Printf("[espn] unreadable pubDate %q", s)
		return time.Time{}
	}
	return t.UTC()
}
