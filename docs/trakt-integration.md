# PAXI Movie — Trakt metadata API

PAXI uses Trakt for public movie and TV metadata only: trending titles, popular titles and search. Trakt does not supply video files, streaming links or distribution rights.

## Local Expo setup

Create a local `.env` file at the project root (do not commit it):

```dotenv
EXPO_PUBLIC_TRAKT_CLIENT_ID=your_trakt_client_id
```

Restart Expo with its cache cleared after changing environment values:

```bash
npx expo start --dev-client -c
```

The app sends the required `trakt-api-key` and `trakt-api-version: 2` headers. Public GET endpoints do not need a Trakt user access token. See the official Trakt authentication guide: https://developer.trakt.tv/docs/authentication-oauth

## Available calls

Import `traktApi` from `src/services/trakt`:

- `traktApi.trendingMovies()`
- `traktApi.trendingShows()`
- `traktApi.popularMovies()`
- `traktApi.popularShows()`
- `traktApi.searchMovies(query)`
- `traktApi.searchShows(query)`

Each method supports optional page and limit values where applicable. Handle HTTP 429 using the returned `retryAfter` value; do not retry in a tight loop.

## Security and product rules

- The Trakt Client ID is a public identifier and may be included in a mobile app.
- Never put a Trakt Client Secret, OAuth refresh token, Supabase service-role key, SMTP credential, Flutterwave secret or R2 secret in this app.
- Trakt metadata must not be presented as proof that PAXI has rights to stream a title.
- Only titles with a separately verified distribution licence may have a Watch action.
- Sponsored Picks must be backed by a real sponsorship agreement and clearly labelled as sponsored.
- Follow Trakt's current branding, attribution and API-use requirements before production release.
