# Contributing

This is a personal project, but issues and pull requests are welcome. Reviews
happen when time allows. For anything large, open an issue first.

## Pull requests

1. Fork the repository and branch from `main`.
2. Keep each pull request to one change.
3. CI must pass: it builds whichever of `ios/` and `api/` you touched.
4. A maintainer reviews and merges. Merging a change under `api/` deploys it.

Contributions are accepted under the [MIT license](LICENSE). Do not add logos,
images, data or code you do not have the right to share.

Commit subjects are short and imperative and describe the change ("Fix standings
decode for missing conference").

## iOS (`ios/`)

You need Xcode 26+. The app talks to `https://api.6man.org` by default.

- Build and run on a simulator, and check the screens you touched. There is no
  test target yet; adding one is a welcome change.
- New files must be added to the **Bird App** target. The `project.pbxproj` diff
  should show only those files. Do not commit `xcuserdata/`.
- Models go under `Bird App/Models/<area>/`, one type per file named after the
  type. A view used by one feature lives in that feature's `Components/`; shared
  views go in `Views/Components/`.
- Use `Log.debug` / `Log.error`, not `print`.
- No hardcoded backend hosts, keys or signing team IDs. The host comes from
  `AppConfig`.

## API (`api/`)

- Run `make fmt` and `make test-all` if you have a database, otherwise
  `make test vet`.
- A new or changed route needs the matching update to `openapi.yaml`.
- Routes that write data must use `RequireWriteKey`.
- Keep the app working: released versions cannot be updated instantly, so do not
  remove or rename response fields.

## Reporting bugs

Include the screen or endpoint, the season or team involved, and logs if you have
them (in Console.app, filter to the `com.bird.Bird-App` subsystem).
