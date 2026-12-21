# App Store Metadata

The App Store listing is versioned in this directory and synced through GitHub Actions.

## English Metadata

- `metadata/en-US.json` is the only App Store locale used by this app.
- Keep text ASCII and English-only.
- The sync script validates App Store length limits before calling App Store Connect.

## Sync Process

Run the `App Store Metadata` workflow from GitHub Actions to sync the listing text without uploading a build.

The `iOS App Store Connect` workflow also syncs this metadata for the marketing version it uploads, so release builds and App Store listing text stay aligned.

If App Store Connect does not allow creating a new editable version yet, the workflow still syncs app-level metadata such as name, subtitle, and privacy URL. Version-specific text such as description, keywords, and release notes is kept here and will sync once an editable App Store version exists.

Required repository secrets are the same App Store Connect secrets used by the iOS upload workflow:

- `APP_STORE_CONNECT_API_KEY_ID`
- `APP_STORE_CONNECT_API_ISSUER_ID`
- `APP_STORE_CONNECT_API_PRIVATE_KEY`

## Screenshots

`screenshots/iphone-6.9/` holds the five App Store screenshots (1320 x 2868 PNG, no transparency). Apple scales the 6.9-inch set down for smaller iPhones, so it covers the required iPhone slot.

The framed versions are designed on the "Not Now App Store screenshots" Design canvas. The raw app screens come from a Debug build in demo mode:

```sh
scripts/capture_screenshots.sh "iPhone 18 Pro Max" build/screenshots
```

Demo mode is Debug-only. Launch with `-NotYetDemo YES` to use an in-memory store seeded with sample purchases (see `NotYet/App/ScreenshotDemo.swift`). Add `-NotYetDemoTab allItems`, `-NotYetDemoDetail YES` or `-NotYetDemoNewPurchase YES` to open those screens. Real user data is never touched.

Screenshots are uploaded to App Store Connect by hand; the metadata workflow does not sync them.
