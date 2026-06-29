# App Store Metadata

The App Store listing is versioned in this directory and synced through GitHub Actions.

## English Metadata

- `metadata/en-US.json` is the only App Store locale used by this app.
- Keep text ASCII and English-only.
- The sync script validates App Store length limits before calling App Store Connect.

## Sync Process

Run the `App Store Metadata` workflow from GitHub Actions to sync the listing text without uploading a build.

The `iOS App Store Connect` workflow also syncs this metadata for the marketing version it uploads, so release builds and App Store listing text stay aligned.

Required repository secrets are the same App Store Connect secrets used by the iOS upload workflow:

- `APP_STORE_CONNECT_API_KEY_ID`
- `APP_STORE_CONNECT_API_ISSUER_ID`
- `APP_STORE_CONNECT_API_PRIVATE_KEY`

Screenshots are not currently versioned here because the repo does not contain App Store screenshot assets yet.
