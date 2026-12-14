package supabase

import (
	"os"

	"github.com/supabase-community/supabase-go"
)

func New() (*supabase.Client, error) {
	url := os.Getenv("SUPABASE_URL")
	key := os.Getenv("SUPABASE_KEY")
	return supabase.NewClient(url, key, nil)
}
