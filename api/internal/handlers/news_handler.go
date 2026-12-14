package handlers

import (
	"context"
	"errors"
	"log"
	"net/http"
	"strconv"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/ryanmogauro/6man/api/internal/models"
	"github.com/ryanmogauro/6man/api/internal/reddit"
	"github.com/ryanmogauro/6man/api/internal/repository"
)

// redditPost is the response DTO. The upstream API shape lives in
// internal/reddit; this is what clients decode.
type redditPost struct {
	ID                  string  `json:"id"`
	Title               string  `json:"title"`
	Author              string  `json:"author"`
	Permalink           string  `json:"permalink"`
	URLOverriddenByDest string  `json:"url_overridden_by_dest,omitempty"`
	Thumbnail           string  `json:"thumbnail,omitempty"`
	CreatedUTC          float64 `json:"created_utc"`
	NumComments         int     `json:"num_comments"`
	Ups                 int     `json:"ups"`
	Selftext            string  `json:"selftext"`

	// Chosen highest-resolution image if available
	ImageURL string `json:"image_url,omitempty"`
}

// NewsSource supplies the articles behind /news/articles.
type NewsSource interface {
	Articles() ([]models.NewsArticle, error)
}

// RedditClient is the slice of the Reddit API this handler needs.
type RedditClient interface {
	TopPosts(ctx context.Context, opts reddit.TopPostsOptions) ([]reddit.Post, error)
}

type NewsHandler struct {
	Client *http.Client
	repo   *repository.NewsRepository
	news   NewsSource

	// reddit may be nil when credentials are not configured; GetTopNBA then
	// reports 503 rather than the server failing to start.
	reddit RedditClient
}

func NewNewsHandler(repo *repository.NewsRepository, news NewsSource, redditClient RedditClient) *NewsHandler {
	return &NewsHandler{
		Client: &http.Client{Timeout: 10 * time.Second},
		repo:   repo,
		news:   news,
		reddit: redditClient,
	}
}

// GET /news/reddit?limit=25&t=day
func (h *NewsHandler) GetTopNBA(c *gin.Context) {
	if h.reddit == nil {
		log.Print("[GetTopNBA] reddit client unavailable; credentials not configured")
		c.AbortWithStatusJSON(http.StatusServiceUnavailable,
			gin.H{"error": "reddit integration is not configured"})
		return
	}

	limit, err := strconv.Atoi(c.DefaultQuery("limit", "25"))
	if err != nil {
		c.AbortWithStatusJSON(http.StatusBadRequest, gin.H{"error": "limit must be an integer"})
		return
	}

	posts, err := h.reddit.TopPosts(c.Request.Context(), reddit.TopPostsOptions{
		Subreddit: "nba",
		Limit:     limit,
		Timeframe: c.DefaultQuery("t", "day"),
	})
	if err != nil {
		// Invalid limit/timeframe are the caller's fault; anything else is upstream.
		if errors.Is(err, reddit.ErrInvalidOptions) {
			c.AbortWithStatusJSON(http.StatusBadRequest, gin.H{"error": err.Error()})
			return
		}
		log.Printf("[GetTopNBA] reddit request failed: %v", err)
		c.AbortWithStatusJSON(http.StatusBadGateway, gin.H{"error": "reddit request failed"})
		return
	}

	out := make([]redditPost, 0, len(posts))
	for i := range posts {
		p := &posts[i]
		out = append(out, redditPost{
			ID:                  p.ID,
			Title:               p.Title,
			Author:              p.Author,
			Permalink:           p.Permalink,
			URLOverriddenByDest: reddit.Unescape(p.URLOverriddenByDest),
			Thumbnail:           reddit.Unescape(p.Thumbnail),
			CreatedUTC:          p.CreatedUTC,
			NumComments:         p.NumComments,
			Ups:                 p.Ups,
			Selftext:            p.Selftext,
			ImageURL:            p.BestImageURL(),
		})
	}

	// A top-level array, which the iOS app decodes as [RedditPost].
	c.JSON(http.StatusOK, out)
}

func (h *NewsHandler) GetESPNArticles(c *gin.Context) {
	articles, err := h.news.Articles()
	if err != nil {
		log.Printf("[GetESPNArticles] %v", err)
		c.JSON(http.StatusBadGateway, gin.H{"error": "news feed request failed"})
		return
	}

	c.JSON(http.StatusOK, articles)
}

func (h *NewsHandler) AddNewsArticle(c *gin.Context) {
	var req models.AddNewsArticleReq

	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "invalid request body: " + err.Error()})
		return
	}

	if req.IsFeatured {
		h.repo.ClearFeaturedArticles()
	}

	err := h.repo.AddNewsArticle(c.Request.Context(), req.Title, req.Link, req.PublishedAt, req.Source, req.ImageURL, req.IsFeatured)

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
		return
	}

	c.JSON(http.StatusOK, gin.H{"message": "Game highlight updated successfully"})
}
