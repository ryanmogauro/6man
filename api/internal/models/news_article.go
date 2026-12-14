package models

import (
	"encoding/json"
	"time"
)

type NewsArticle struct {
	ID          int64     `json:"id" db:"id"`
	Title       string    `json:"title" db:"title"`
	Link        string    `json:"link" db:"link"`
	Description *string   `json:"description,omitempty" db:"description"`
	Author      *string   `json:"author,omitempty" db:"author"`
	PublishedAt time.Time `json:"published_at" db:"published_at"`
	Source      string    `json:"source" db:"source"`
	ImageURL    *string   `json:"image_url,omitempty" db:"image_url"`
	IsFeatured  bool      `json:"is_featured" db:"is_featured"`
	IsActive    bool      `json:"is_active" db:"is_active"`
	CreatedAt   time.Time `json:"created_at" db:"created_at"`
}

// UnmarshalJSON implements custom JSON unmarshaling to handle time parsing
func (n *NewsArticle) UnmarshalJSON(data []byte) error {
	type Alias NewsArticle
	aux := &struct {
		*Alias
		PublishedAt string `json:"published_at"`
		CreatedAt   string `json:"created_at"`
	}{
		Alias: (*Alias)(n),
	}

	if err := json.Unmarshal(data, &aux); err != nil {
		return err
	}

	if aux.PublishedAt != "" {
		if t, err := time.Parse(time.RFC3339, aux.PublishedAt); err == nil {
			n.PublishedAt = t
		} else if t, err := time.Parse("2006-01-02T15:04:05", aux.PublishedAt); err == nil {
			n.PublishedAt = t
		} else {
			return err
		}
	}

	if aux.CreatedAt != "" {
		if t, err := time.Parse(time.RFC3339, aux.CreatedAt); err == nil {
			n.CreatedAt = t
		} else if t, err := time.Parse("2006-01-02T15:04:05", aux.CreatedAt); err == nil {
			n.CreatedAt = t
		} else {
			return err
		}
	}

	return nil
}
