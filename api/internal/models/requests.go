package models

import "time"

// Inbound request payloads. These are API contract, not domain records, and are
// validated by gin's binding tags before reaching a handler.

type AddGameHighlightRequest struct {
	GameID        int64  `json:"game_id" binding:"required"`
	HighlightLink string `json:"highlight_link" binding:"required"`
}

type AddNewsArticleReq struct {
	Title       string    `json:"title" binding:"required"`
	Link        string    `json:"link" binding:"required"`
	PublishedAt time.Time `json:"published_at" binding:"required"`
	Source      string    `json:"source" binding:"required"`
	ImageURL    string    `json:"image_url" binding:"required"`
	IsFeatured  bool      `json:"is_featured" binding:"required"`
}
