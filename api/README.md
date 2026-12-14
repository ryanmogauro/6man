# Bird API

A Go API for NBA players, teams, games, stats, standings and news, with live
scores over WebSockets. Built with Gin on Postgres (Supabase).

## Requirements

- Go 1.25 or later
- A Supabase project holding the data. The database schema and the jobs that
  populate it are not part of this repository.
- AWS credentials that can read an S3 bucket containing
  `team_id_mapping.json`, `player_id_mapping.json` and `game_id_mapping.json`,
  which map BallDontLie IDs to database IDs. The server will not start without
  them.

## Configuration

The server reads environment variables, and loads a `.env` file if one exists.

| Variable | Purpose |
|---|---|
| `SUPABASE_URL`, `SUPABASE_KEY` | Supabase REST access (required) |
| `SUPABASE_STRING` | Postgres connection string (required) |
| `MAPPINGS_BUCKET` | S3 bucket with the ID mappings (default `bird-app-configs`) |
| `BDL_API_KEY` | BallDontLie key for live scores and odds |
| `API_WRITE_KEY` | Secret for the write routes, sent as `X-API-Key`. Writes are rejected if unset |
| `REDDIT_CLIENT_ID`, `REDDIT_CLIENT_SECRET`, `REDDIT_USER_AGENT` | Enables `/news/reddit` |
| `STEP_FUNCTION_ARN` | AWS Step Functions workflow to start when a game ends |
| `PORT` | Listen port (default `8080`) |

## Running

Run these from the `api/` directory.

```bash
make run
```

```bash
curl http://localhost:8080/healthz
```

The HTTP API is described in [`openapi.yaml`](openapi.yaml), and
[`bird-api.insomnia.json`](bird-api.insomnia.json) is an Insomnia collection of
example requests.

## Testing

```bash
make test
```

`make test-integration` runs against the database in `SUPABASE_STRING`.

## Deployment

See [`infra/README.md`](infra/README.md) for the Terraform and GitHub Actions
setup on AWS.

## License

[MIT](../LICENSE)
