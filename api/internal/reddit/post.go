package reddit

import (
	"html"
	"path"
	"strings"
)

// Listing is Reddit's envelope around a page of posts.
type Listing struct {
	Data struct {
		Children []struct {
			Data Post `json:"data"`
		} `json:"children"`
	} `json:"data"`
}

// Post is a subreddit post as Reddit returns it.
type Post struct {
	ID                  string  `json:"id"`
	Title               string  `json:"title"`
	Author              string  `json:"author"`
	Permalink           string  `json:"permalink"`
	URLOverriddenByDest string  `json:"url_overridden_by_dest"`
	Thumbnail           string  `json:"thumbnail"`
	PostHint            string  `json:"post_hint"`
	CreatedUTC          float64 `json:"created_utc"`
	NumComments         int     `json:"num_comments"`
	Ups                 int     `json:"ups"`
	Selftext            string  `json:"selftext"`

	Preview *struct {
		Images []struct {
			Source struct {
				URL    string `json:"url"`
				Width  int    `json:"width"`
				Height int    `json:"height"`
			} `json:"source"`
			Resolutions []struct {
				URL    string `json:"url"`
				Width  int    `json:"width"`
				Height int    `json:"height"`
			} `json:"resolutions"`
			Variants map[string]any `json:"variants"`
			ID       string         `json:"id"`
		} `json:"images"`
		Enabled bool `json:"enabled"`
	} `json:"preview"`
}

// Unescape decodes the HTML entities Reddit embeds in preview URLs (&amp;).
func Unescape(u string) string {
	if u == "" {
		return ""
	}
	return html.UnescapeString(u)
}

func isImageURL(u string) bool {
	if u == "" {
		return false
	}
	// strip query before checking extension
	base := strings.Split(u, "?")[0]
	switch strings.ToLower(path.Ext(base)) {
	case ".jpg", ".jpeg", ".png", ".webp", ".gif":
		return true
	default:
		return false
	}
}

func bestPreviewURL(p *Post) string {
	if p.Preview != nil && len(p.Preview.Images) > 0 {
		// Reddit's preview.source is the largest available rendition.
		if src := p.Preview.Images[0].Source.URL; src != "" {
			return Unescape(src)
		}
		// Fallback: last item in resolutions (largest among resolutions)
		if rs := p.Preview.Images[0].Resolutions; len(rs) > 0 {
			return Unescape(rs[len(rs)-1].URL)
		}
	}
	return ""
}

// BestImageURL picks the highest-quality image available for a post, or "" if
// the post has none.
func (p *Post) BestImageURL() string {
	// 1) Prefer preview.source (highest resolution)
	if u := bestPreviewURL(p); u != "" {
		return u
	}
	// 2) If it's an image link, use the overridden dest
	if isImageURL(p.URLOverriddenByDest) {
		return Unescape(p.URLOverriddenByDest)
	}
	// 3) If thumbnail is a real URL, use it as a last resort
	if strings.HasPrefix(p.Thumbnail, "http") {
		return Unescape(p.Thumbnail)
	}
	return ""
}
