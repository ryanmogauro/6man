package handlers

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
)

// The guarded handler records whether it ran, so a case can tell "the request
// was rejected" apart from "the handler ran and returned something unexpected".
func guardedRouter(key string) (*gin.Engine, *bool) {
	reached := false

	r := gin.New()
	r.POST("/write", RequireWriteKey(key), func(c *gin.Context) {
		reached = true
		c.JSON(http.StatusOK, gin.H{"ok": true})
	})

	return r, &reached
}

func TestRequireWriteKey(t *testing.T) {
	const key = "correct-horse-battery-staple"

	tests := []struct {
		name       string
		configured string
		header     string
		sendHeader bool
		wantStatus int
		wantReach  bool
	}{
		{"correct key passes", key, key, true, http.StatusOK, true},
		{"wrong key rejected", key, "not-the-key-at-all-no", true, http.StatusUnauthorized, false},
		{"missing header rejected", key, "", false, http.StatusUnauthorized, false},
		{"empty header rejected", key, "", true, http.StatusUnauthorized, false},
		// A wrong key of a different length must be rejected the same way as a
		// wrong key of the right length, and must not panic.
		{"short key rejected", key, "x", true, http.StatusUnauthorized, false},
		{"long key rejected", key, key + "extra", true, http.StatusUnauthorized, false},
		// Fails closed. An unconfigured deployment must not serve writes, and
		// must not be opened by sending no header at all.
		{"unconfigured rejects a valid-looking key", "", key, true, http.StatusServiceUnavailable, false},
		{"unconfigured rejects an absent header", "", "", false, http.StatusServiceUnavailable, false},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			r, reached := guardedRouter(tc.configured)

			req := httptest.NewRequest(http.MethodPost, "/write", nil)
			if tc.sendHeader {
				req.Header.Set(WriteKeyHeader, tc.header)
			}

			w := httptest.NewRecorder()
			r.ServeHTTP(w, req)

			if w.Code != tc.wantStatus {
				t.Errorf("status = %d, want %d (body %s)", w.Code, tc.wantStatus, w.Body.String())
			}
			if *reached != tc.wantReach {
				t.Errorf("handler reached = %v, want %v", *reached, tc.wantReach)
			}
		})
	}
}

// The rejection must not echo the configured key back, in a message or anywhere
// else, since the body is the one part of the response an attacker always sees.
func TestRequireWriteKeyDoesNotLeakTheKey(t *testing.T) {
	const key = "super-secret-value"

	for _, configured := range []string{key, ""} {
		r, _ := guardedRouter(configured)

		req := httptest.NewRequest(http.MethodPost, "/write", nil)
		req.Header.Set(WriteKeyHeader, "wrong")
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)

		if body := w.Body.String(); strings.Contains(body, key) {
			t.Errorf("response body leaked the key: %s", body)
		}
	}
}
