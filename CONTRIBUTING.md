# Contributing

## Commits

Use Conventional Commits for every commit message:

```text
type(scope): summary
```

Common release-producing types:

- `feat:` creates a minor release.
- `fix:` creates a patch release.
- `perf:` creates a patch release.
- `feat!:` or a `BREAKING CHANGE:` footer creates a major release.

Useful non-release types:

- `chore:`
- `docs:`
- `test:`
- `refactor:`
- `build:`
- `ci:`

Examples:

```text
feat(purchase): add ready decision actions
fix(price): reject negative values
chore(release): setup release automation
```

## Positioning and App Store copy

Read [`store/POSITIONING.md`](store/POSITIONING.md) before writing anything users see outside the app: the listing, screenshots, README or website. It covers the promise, the claims to avoid and the keyword strategy. Listing copy lives in `store/locales/`, one file per locale. When a change adds or removes a feature, a price or a currency, update those files in the same pull request.

## Releases

Release Please watches commits pushed to `main`.

When releasable commits exist, it opens or updates a release PR that updates:

- `CHANGELOG.md`
- `.release-please-manifest.json`
- `version.txt`
- `Config/Version.xcconfig`

Merging the release PR creates the GitHub release and tag.

## CI

Jobs run on the maintainer's Mac, through this repository's `not-now-mac` runner. `scripts/ci/install-runner.sh` installs or recovers it as a launchd user service in `~/.local/share/github-actions/not-now`. Jobs queue while the Mac is off or logged out.

Pull requests from forks are checked on a GitHub-hosted runner instead, and wait for the maintainer's approval. Maintainers: read any change under `.github/` before approving a fork's run, because a workflow edited in a fork could ask for the Mac.
