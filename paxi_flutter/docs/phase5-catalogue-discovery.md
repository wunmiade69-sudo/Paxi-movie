# PAXI Flutter — Phase 5 catalogue discovery and external movie metadata

Status: implementation wired. The owner has registered a Trakt Development app and supplied its Client ID. Home and Explore now call the read-only Trakt endpoints. Flutter SDK, live network and real-device checks remain pending in the current workspace environment.

## Provider selection

PAXI is planned to support advertising and paid memberships. The free TMDB developer API is limited to non-commercial projects; TMDB defines commercial use by whether the primary purpose is to generate revenue for the owner. Watchmode's free Developer tier is likewise non-commercial and requires attribution. Trakt's current API Use Policy expressly permits free or paid applications, including applications supported by ads or subscriptions, on Standard API access, provided the app follows the policy. Trakt Standard limits unauthenticated GET requests to 500 calls per 5 minutes per Client ID + public IP. The current integration therefore uses Trakt as the first discovery provider, not TMDB or Watchmode's non-commercial free tier.

References:
- Trakt API Use Policy: https://developer.trakt.tv/docs/api-use-policy
- Trakt API app registration: https://developer.trakt.tv/docs/create-an-app
- Trakt API authentication: https://developer.trakt.tv/docs/authentication-oauth
- Trakt rate limits: https://developer.trakt.tv/docs/rate-limiting
- Trakt image use: https://developer.trakt.tv/docs/images
- TMDB FAQ: https://developer.themoviedb.org/docs/faq
- Watchmode pricing: https://api.watchmode.com/pricing

## API calls implemented

- `GET https://api.trakt.tv/movies/trending?extended=full&page=1&limit=20`
- `GET https://api.trakt.tv/shows/trending?extended=full&page=1&limit=20`
- `GET https://api.trakt.tv/search/movie?...` and `GET https://api.trakt.tv/search/show?...`

Each request sends `trakt-api-version: 2`, `trakt-api-key: <TRAKT_CLIENT_ID>`, and JSON accept/content-type headers. Responses are de-duplicated while in flight and cached in memory for 10 minutes. HTTP 429 is handled with a user-friendly rate-limit message; `Retry-After` is captured for diagnostic use. Search is debounced in the Explore screen.

## Key provisioning

The Trakt value is a **Client ID**, not a private server key. Trakt public read-only catalogue calls only need that Client ID; do not place a Trakt Client Secret in the Flutter binary. Trakt app registration currently asks for an app link/repository/docs/store page, a public privacy policy link and a visible notice: "Your app uses Trakt but is not endorsed or certified by Trakt." The owner registered the PAXI Development app and supplied its public Client ID. The Flutter development build now uses that ID by default. The Development app is for the owner and up to 16 invited testers; before public production release, create/request the separate Trakt Production app and pass its Client ID through `TRAKT_CLIENT_ID`. The development Client ID is deliberately not used as a production fallback.

The example config contains the development Client ID. The app also has this value as a development-only default so discovery works in a development build without a manual key paste. To override it, set it in the local ignored file `env/development.json`. For a production build, start from `env/production.example.json` and supply the separate Trakt Production Client ID:

```json
{
  "TRAKT_CLIENT_ID": "PASTE_YOUR_TRAKT_CLIENT_ID_HERE"
}
```

Keep the existing `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` and `APP_ENV` fields. For builds, pass the same field via `--dart-define-from-file` or the build pipeline's protected configuration. The Client ID is a public identifier, but still keep local environment files out of source control.

## Artwork and attribution

Trakt explicitly prohibits hotlinking its image CDN and requires image caching. `TraktImageCache` downloads HTTPS artwork into the app's application-support directory and `TraktArtwork` displays the cached local file. The UI includes the required non-endorsement notice and a Trakt data attribution link.

## Important separation: discovery versus PAXI playback

Trakt supplies catalogue metadata, not movie files, licenses or streaming playback. A movie or show appearing in Trending or Search is not automatically available to watch in PAXI. `Watch Now`, streaming authorization and downloads must continue to use only titles and media assets published in the PAXI database and authorized by existing PAXI backend functions. The details sheet states this clearly and does not present external metadata as playable content.

## UI terminology

- Home
- Explore
- Trending Movies
- Trending TV Shows
- Recently Added to PAXI
- Search Movies or TV Shows
- Movie / TV Show
- My Account
- Downloads

The wording is friendly streaming-app terminology without copying another product's logo, assets or proprietary text.

## Files added or updated

- `lib/config/app_config.dart` — `TRAKT_CLIENT_ID` build-time configuration.
- `lib/app/app_providers.dart` — client, trending and search providers.
- `lib/features/catalogue/domain/trakt_title.dart` — typed Trakt data mapping.
- `lib/features/catalogue/data/trakt_api_client.dart` — read-only API client, request de-duplication, caching and rate-limit handling.
- `lib/features/catalogue/data/trakt_image_cache.dart` and `presentation/trakt_artwork.dart` — required image caching.
- `lib/features/catalogue/presentation/trakt_title_card.dart` and `trakt_attribution.dart` — streaming-style poster cards, details and attribution.
- `lib/features/catalogue/presentation/home_page.dart` — Home sections and the PAXI-only Recently Added row.
- `lib/features/discover/discover_page.dart` — title search and Movies / TV Shows filters, connected to the matching Trakt endpoint for each filter.
- `tool/trakt_smoke_test.dart` — live smoke test for trending and search endpoints.
- `.github/workflows/paxi-flutter-integration.yml` — Flutter format/analyze/test plus live Trakt check.
- `test/features/catalogue/trakt_title_test.dart` — model mapping tests.

## Verification gate

Run the direct Trakt live smoke test from the Flutter project root with `dart run tool/trakt_smoke_test.dart`. It checks trending Movies, trending TV Shows, movie search, TV-show search and combined search. The GitHub Actions workflow runs this check after Flutter formatting, analysis and tests.

Run locally:

```sh
flutter pub get
dart format --set-exit-if-changed lib test tool
flutter analyze
flutter test
dart run tool/trakt_smoke_test.dart
flutter run --dart-define-from-file=env/development.json
```

Check trending movie/show API calls, title search, the cached artwork while offline after first load, rate-limit handling, PAXI DB recently-added content, and confirm no Trakt-only result can enter playback or downloads without a matching PAXI media entitlement.
