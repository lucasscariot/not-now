# App Store

The App Store listing, screenshots and release process live in this directory and in GitHub Actions. A release goes from merge to "Waiting for Review" without anyone opening App Store Connect.

## Release flow

1. Merge pull requests to `main` with Conventional Commit titles. Release Please keeps a release pull request open with the next version and changelog.
2. Merge the release pull request. Release Please tags it and publishes a GitHub release. It uses `RELEASE_PLEASE_TOKEN`, so the release event starts other workflows (a release made with `GITHUB_TOKEN` would not).
3. The `App Store Release` workflow (`.github/workflows/ios-app-store-connect.yml`) runs:
   - **prepare** validates the metadata and screenshots and works out the version (from the tag, such as `not-yet-v0.8.2`) and build number (`<run number>.<attempt>`).
   - **build** (macOS) selects the newest installed Xcode release, runs the tests, archives and uploads the build.
   - **release** (Linux) syncs the listing text, waits for Apple to process the build (usually 5 to 15 minutes), attaches it to the version, syncs the screenshots, checks everything App Review needs and submits the version for review.

Apple releases the version once it is approved, because its release type is "After approval" in App Store Connect.

### Running it by hand

Run `App Store Release` from the Actions tab. Each step checks what is already in place, so it is safe to run again.

| Input | Use |
| --- | --- |
| `marketing_version` | Version to release. Blank uses `Config/Version.xcconfig`. |
| `upload_build` | Off: reuse a build already uploaded for the version, for example after a timeout or a failed preflight check. |
| `build_number` | With `upload_build` off: the build to attach. Blank takes the newest valid build. |
| `submit_for_review` | Submit once everything is in place. Off by default for manual runs; always on for releases. |
| `internal_testing_only` | TestFlight internal testing only. Skips the App Store steps, as such builds can not go to the App Store. |
| `dry_run` | Upload and change nothing. Prints what would happen. |
| `xcode_version` | Pin Xcode, such as `26.6`. The repository variable `XCODE_VERSION` does the same for every run. |

### When a release stops

- **Another version is still in review.** App Store Connect allows one version in flight. The build still uploads, then the metadata step stops with a message. Once the earlier version is approved or rejected, run the workflow by hand with `upload_build` off and `submit_for_review` on.
- **The preflight check fails.** The log lists each missing item (age rating, pricing, availability, build, export compliance, App Review contact, screenshots per locale). Fix them, then run again with `upload_build` off.
- **A version is already being prepared under another number**, such as a rejected `0.8.2` when `0.8.3` ships. The workflow renames it to the new number, as Apple allows only one editable version.

## Metadata

- `metadata/en-US.json` holds the English listing. Every locale in its `locales` list (`en-GB`, the app's primary language, and `en-US`) receives the same text and screenshots.
- Keep text ASCII and English-only.
- The sync script validates App Store length limits before calling App Store Connect.
- What's New is generated for each version by `scripts/release_notes.rb` and is only sent once a version of the app has been released (App Store Connect refuses it on the first version):
  - If `app-store/release-notes/<version>.txt` exists, its text is used as written. Add one in the release-please PR when you want hand-written notes.
  - Otherwise the version's `CHANGELOG.md` section is used: Features, Bug Fixes and Performance entries become one sentence each. Entries scoped `app-store`, `ci`, `build`, `deps`, `release`, `docs`, `test` or `chore` are left out, so give internal commits one of those scopes.
  - A release with no user-facing entry says "Bug fixes and small improvements."
  - Preview it with `ruby scripts/release_notes.rb <version>`.

Run the `App Store Metadata` workflow to sync the listing text without uploading a build. It also runs when files in this directory change on `main`. Text that belongs to a version already in review or live is skipped.

## Screenshots

Each folder in `screenshots/` is one device size, uploaded to every metadata locale:

| Folder | App Store Connect display type | Size (portrait) |
| --- | --- | --- |
| `iphone-6.9/` | `APP_IPHONE_67` | 1320 x 2868 |
| `iphone-6.5/` | `APP_IPHONE_65` | 1284 x 2778 |
| `ipad-13/` | `APP_IPAD_PRO_3GEN_129` | 2064 x 2752 |

Files upload in name order, up to ten per folder, as PNG without transparency. A set is only replaced when a file's checksum changes, so releases do not upload the same screenshots again. Display types without a folder here are left as they are in App Store Connect. Review needs both iPhone and iPad screenshots, because the app runs on iPad.

The framed versions are designed on the "Not Now App Store screenshots" Design canvas. The raw app screens come from a Debug build in demo mode:

```sh
scripts/capture_screenshots.sh "iPhone 18 Pro Max" build/screenshots
scripts/capture_screenshots.sh "iPad Pro 13-inch (M5)" build/screenshots-ipad
```

Demo mode is Debug-only. Launch with `-NotYetDemo YES` to use an in-memory store seeded with sample purchases (see `NotYet/App/ScreenshotDemo.swift`). Add `-NotYetDemoTab allItems`, `-NotYetDemoDetail YES` or `-NotYetDemoNewPurchase YES` to open those screens. Real user data is never touched.

## Scripts

- `scripts/update_app_store_metadata.rb` syncs the listing text and creates the App Store version.
- `scripts/app_store_release.rb` waits for the build, attaches it, syncs screenshots, runs the preflight check and submits.
- `scripts/app_store_connect.rb` holds the shared App Store Connect API client.

Both scripts take `VALIDATE_ONLY=true` (local checks, no network) and `DRY_RUN=true` (reads App Store Connect, changes nothing).

## Secrets

- `APP_STORE_CONNECT_API_KEY_ID`
- `APP_STORE_CONNECT_API_ISSUER_ID`
- `APP_STORE_CONNECT_API_PRIVATE_KEY`, the raw `.p8` contents
- `APPLE_TEAM_ID`, for signing
- `RELEASE_PLEASE_TOKEN`, a token that can create releases and start workflows

## One-time setup in App Store Connect

These are set by hand once and carry over to every version. The workflow does not change them:

- App Privacy answers (data collection). The API has no endpoint for them.
- EU Digital Services Act trader status. The API has no endpoint for it.
- The age rating questionnaire, including questions Apple adds over time.
- Pricing and availability, the content rights declaration and the App Review contact details.

The preflight check reports anything in the last two items that is missing before it submits.
