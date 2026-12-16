# PAXI Movie — Trakt integration

Trakt provides PAXI's public movie and TV discovery metadata. It does **not** provide movie files, trailer playback, streaming links, download links, or distribution rights.

## Flutter implementation

The active Flutter integration lives under `paxi_flutter/lib/features/catalogue/`:

- `data/trakt_api_client.dart`: read-only HTTP client for Trakt's documented API.
- `data/catalogue_metadata_provider.dart`: provider interface used by the app.
- `app/app_providers.dart`: Riverpod wiring for the Trakt client and catalogue queries.
- `domain/trakt_title.dart`: maps Trakt movie and show records into PAXI's discovery model.
- `data/trakt_image_cache.dart` and `presentation/trakt_artwork.dart`: download and cache artwork on-device rather than hotlinking Trakt image URLs.
- `presentation/trakt_attribution.dart`: required non-endorsement notice and link to Trakt.

The Home and Explore screens use the Flutter client for trending movies, trending TV shows, popular titles, recent movie releases, search and genre filtering. PAXI's own published library remains separate and comes from Supabase.

The older TypeScript service under `src/services/trakt.ts` belongs to the earlier app implementation. Do not add a second Flutter integration or wire the legacy TypeScript service into the Flutter app.

## Supported public discovery requests

The Flutter client currently supports:

- Trending movies and TV shows.
- Popular movies and TV shows, optionally filtered by genre.
- Recent movie releases.
- Movie search, TV-show search and combined search.

Public discovery GET requests use:

- `trakt-api-version: 2`
- `trakt-api-key: <Client ID>`
- `Accept: application/json`

A user access token is not required for these public GET endpoints. Do not put a Trakt Client Secret or OAuth refresh token in the Flutter app.

## Caching and request behaviour

- Successful title responses are cached in memory for 10 minutes.
- Identical in-flight requests are coalesced.
- A `429 Too Many Requests` response honours Trakt's `Retry-After` header, or its `X-Ratelimit` reset timestamp when provided.
- When both rate-limit headers are missing, the client uses bounded exponential cooldown with jitter.
- During a cooldown, cached results remain available and new network requests are paused.
- Temporary upstream `502`, `503` and `504` errors receive a short cooldown rather than causing an immediate retry loop.
- The client does not automatically retry failed requests. The UI can show a retry action after the cooldown.

Trakt's currently published Standard unauthenticated GET limit is 500 requests per 5 minutes per Client ID + public IP. Devices sharing the same public IP share this unauthenticated bucket. Limits and buckets can change; treat the response headers and current Trakt rate-limit documentation as authoritative rather than hardcoding this value into application logic.

## Development setup

The repository's development build uses the Development Client ID already configured for Flutter development. It is a public identifier, not a password. For a different development app, pass the Client ID explicitly:

```bash
cd paxi_flutter
flutter run \
  --dart-define=APP_ENV=development \
  --dart-define=TRAKT_CLIENT_ID=YOUR_DEVELOPMENT_CLIENT_ID
```

GitHub Actions runs the Trakt smoke test against the configured development ID. It checks trending movies, trending shows, popular titles, genre filtering, recent releases, movie search, show search and combined search.

Run the same test locally with:

```bash
cd paxi_flutter
flutter pub get
dart run tool/trakt_smoke_test.dart
```

## Production Client ID

Every new Trakt API app starts as a Development app. Development access is intended for the developer and up to 16 invited testers. When PAXI is ready for public launch:

1. Open Trakt Developer **My Apps**.
2. Select PAXI's Development app and request Production access.
3. Provide the requested app description, repository or app link, privacy-policy link, Trakt non-endorsement notice, expected monthly active users and service integrations.
4. For PAXI's current read-only discovery integration, request read-only Production access. Trakt issues a separate Production Client ID when access is granted.
5. Store that Production Client ID in the protected release environment and supply it at build time. Never commit it as a production value in source control.

The Flutter configuration accepts `TRAKT_CLIENT_ID` at build time. It deliberately rejects the known Development Client ID when `APP_ENV=production`, preventing the development identifier from being shipped accidentally.

Example release command (supply real values through the protected release environment; do not place private Supabase service-role keys here):

```bash
cd paxi_flutter
flutter build appbundle --release \
  --dart-define=APP_ENV=production \
  --dart-define=TRAKT_CLIENT_ID="$TRAKT_PRODUCTION_CLIENT_ID" \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_PUBLISHABLE_KEY="$SUPABASE_PUBLISHABLE_KEY"
```

This command is a release configuration example, not proof that Trakt Production access has been granted. PAXI must obtain and use its own Production Client ID before public release. If the production ID is not supplied, Trakt catalogue discovery remains unconfigured rather than silently falling back to the Development ID.

## Product and rights rules

- Trakt metadata is for discovery. It is not proof that PAXI has permission to stream or download a title.
- Only PAXI titles with separately verified rights may expose Watch or Download actions.
- Do not bulk-harvest Trakt or mirror its catalogue as a reusable dataset.
- Do not resell Trakt API access or expose PAXI's Client ID as a service for other apps.
- Cache artwork and responses for PAXI's own user-facing features, and respect rate limits.
- Keep the required notice in the app's About/credits information and in the applicable app-store description: **"PAXI Movie uses Trakt but is not endorsed or certified by Trakt."**
- Trakt does not grant ownership of images or other third-party material. Confirm the applicable image rights before commercial use.

## Official references

- API Use Policy: https://developer.trakt.tv/docs/api-use-policy
- Rate limiting: https://developer.trakt.tv/docs/rate-limiting
- Create an app and request Production access: https://developer.trakt.tv/docs/create-an-app
- Authentication and PKCE: https://developer.trakt.tv/docs/authentication-oauth
- Status codes: https://developer.trakt.tv/docs/status-codes
