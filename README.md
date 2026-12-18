# 6man

<img width="512" height="512" alt="AppIcon-iOS-Dark-1024x1024@1x" src="https://github.com/user-attachments/assets/bbe52ccf-f991-41c9-9e94-ad667f5a83fe" />


https://github.com/user-attachments/assets/572854af-c0a2-463c-99e9-e44828ec4536



An NBA companion app for iPhone and iPad, along with the API supporting it. Live scores over
WebSockets, box scores and shot charts, player and franchise histories,
standings, the playoff bracket and league leaders, with era-accurate team
branding back to the 1976 ABA merger.

<!-- Screenshots: docs/screenshots/games.png, player.png, ... -->

## What's here

| Directory | What it is | Docs |
| --- | --- | --- |
| [`ios/`](ios) | SwiftUI app (the Xcode project is named "Bird App") | [ios/README.md](ios/README.md) |
| [`api/`](api) | Go API on Postgres, with live scores over WebSockets | [api/README.md](api/README.md), [OpenAPI spec](api/openapi.yaml) |
| [`api/infra/`](api/infra) | Terraform for the hosted deployment on AWS | [api/infra/README.md](api/infra/README.md) |

The database schema, the data ingestion jobs and the background functions that
keep the data current are **not** part of this repository.

## Quick start

**The app** works out of the box against the hosted API at `api.6man.org`:

```bash
git clone https://github.com/ryanmogauro/6man.git
open "6man/ios/Bird App.xcodeproj"
```

Requires Xcode 26 or newer. Press Run on an iOS simulator.

**The API** cannot yet be run from a fresh clone alone: it needs a populated
Supabase database, a BallDontLie API key and ID mapping files in S3, none of which is included here. Its
unit tests need neither:

```bash
cd 6man/api && make test
```

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).
Report security problems privately, as described in [SECURITY.md](SECURITY.md).

## License

The source code is [MIT](LICENSE) © Ryan Mogauro. Team names, logos, colors and
third-party data are **not** covered by that license; see [NOTICE](NOTICE).

This project is not affiliated with, endorsed by, or sponsored by the NBA, the
NCAA or any team.
