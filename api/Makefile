.PHONY: build test test-integration test-all vet fmt run

build:
	go build ./...

# Unit tests: no database required.
test:
	go test ./...

# Integration tests: hit the real database. Requires SUPABASE_STRING.
test-integration:
	go test -tags=integration -count=1 ./...

test-all: vet test test-integration

vet:
	go vet ./...
	go vet -tags=integration ./...

fmt:
	gofmt -l -w ./cmd ./internal ./pkg

run:
	go run ./cmd/server
