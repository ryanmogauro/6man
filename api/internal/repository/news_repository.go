package repository

import (
	"context"
	"fmt"
	"time"

	sp "github.com/supabase-community/supabase-go"
)

type NewsRepository struct {
	client *sp.Client
}

func NewNewsRepository(client *sp.Client) *NewsRepository {
	return &NewsRepository{client: client}
}

func (n *NewsRepository) AddNewsArticle(ctx context.Context, title string, link string, publishedAt time.Time, source string, imageURL string, isFeatured bool) error {
	article := map[string]interface{}{
		"title":        title,
		"link":         link,
		"published_at": publishedAt,
		"source":       source,
		"image_url":    imageURL,
		"is_active":    true,
		"is_featured":  isFeatured,
	}

	_, _, err := n.client.From("news_articles").
		Upsert(article, "", "", "link").
		Execute()

	if err != nil {
		return fmt.Errorf("failed to upsert news article: %w", err)
	}

	return nil
}

func (n *NewsRepository) ClearFeaturedArticles() error {
	update := map[string]interface{}{
		"is_featured": false,
	}

	_, _, err := n.client.From("news_articles").
		Update(update, "", "").
		Eq("is_featured", "true").
		Execute()

	if err != nil {
		return fmt.Errorf("failed to clear featured articles: %w", err)
	}

	return nil
}
