package handlers

import (
	"crypto/sha256"
	"crypto/subtle"
	"net/http"

	"github.com/gin-gonic/gin"
)

// WriteKeyHeader carries the shared secret on requests to the write endpoints.
const WriteKeyHeader = "X-API-Key"

// RequireWriteKey guards the handlers that change data with a shared secret.
// An empty key fails closed with 503, so a missing environment variable cannot
// expose the write endpoints.
func RequireWriteKey(key string) gin.HandlerFunc {
	// Hashing first keeps the comparison constant-time: ConstantTimeCompare
	// returns early on a length mismatch.
	want := sha256.Sum256([]byte(key))
	configured := key != ""

	return func(c *gin.Context) {
		if !configured {
			c.AbortWithStatusJSON(http.StatusServiceUnavailable, gin.H{
				"error": "write endpoints are disabled: API_WRITE_KEY is not configured",
			})
			return
		}

		got := sha256.Sum256([]byte(c.GetHeader(WriteKeyHeader)))
		if subtle.ConstantTimeCompare(got[:], want[:]) != 1 {
			c.AbortWithStatusJSON(http.StatusUnauthorized, gin.H{"error": "unauthorized"})
			return
		}

		c.Next()
	}
}
