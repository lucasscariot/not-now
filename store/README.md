# store/

Positioning and App Store listing copy for Not Now. Marketing decisions live here, next to the code they describe.

| File | What it holds |
| --- | --- |
| [`POSITIONING.md`](POSITIONING.md) | Who the app is for, what it promises, price comparison, claims to avoid, tone, keyword strategy |
| `locales/<locale>.yaml` | One listing per App Store locale: name, subtitle, keywords, promotional text, description, and copy for five screenshots |

`status` in each locale file is `ready` (can go live with the current app) or `hold` (written, but the app needs work first; the reason is in the file's first line).

## Not published automatically

Nothing in this folder reaches App Store Connect. The release scripts still read [`app-store/metadata/en-US.json`](../app-store/metadata/en-US.json), which sends one English text to both `en-GB` and `en-US`, and they reject other languages and non-ASCII text. To publish a listing from here:

- **English:** copy the fields into `app-store/metadata/en-US.json`. The two English files differ only in their keywords, spelling and currency order, so pick one until the script supports a file per locale. Merging a change under `app-store/` to `main` syncs it to App Store Connect.
- **Other languages:** enter them in App Store Connect by hand, or extend `scripts/update_app_store_metadata.rb` to read these files.

The files are kept out of `app-store/` on purpose, so that editing a draft never starts a sync.

## Changing a listing

1. Read `POSITIONING.md` first, and update it when the positioning itself changes.
2. Check each claim against the code. If a feature, price or supported currency changes, update every locale in the same pull request.
3. Stay inside the limits: name 30, subtitle 30, keywords 100, promotional text 170, description 4,000 characters. Update the counts in the comments.
4. Keywords are comma separated with no spaces. Leave out words already in that locale's name or subtitle, plurals of a word already there, other apps' names, and App Store category names.
