# PAXI Movie — Trakt metadata integration

Trakt powers the public discovery experience in PAXI: trending movies, trending TV shows, metadata search, title years, ratings, genres, summaries and artwork. Trakt does not supply movie files, streaming links or distribution rights.

## What is connected

- Home: Trending Movies and Trending TV Shows shelves.
- Explore: search movies and TV shows, switch media type, view trending lists, and inspect title metadata.
- API requests use `trakt-api-key` and `trakt-api-version: 2`. Public discovery GET calls do not need a Trakt user access token.
- Responses are cached in memory for 60 seconds and duplicate in-flight requests are coalesced.
- `extended=full` requests include images when available. The app downloads posters to its local file cache and passes only local file URIs to image components. Do not hotlink Trakt's image CDN.

## Local setup

The public PAXI Trakt Client ID is configured in `src/config/trakt.ts`. It can be overridden through Expo's public environment variable:

```dotenv
EXPO_PUBLIC_TRAKT_CLIENT_ID=your_trakt_client_id
```

Restart Expo after changing the value:

```bash
npx expo start --dev-client -c
```

## Run the live API smoke test

With Node.js 22 or newer and network access to `api.trakt.tv`:

```bash
npm run test:trakt
```

The script checks trending movies, trending TV shows, movie search and TV-show search. It reads the configured public Client ID and does not print it. HTTP 429 responses fail clearly rather than retrying in a tight loop.

GitHub Actions also has a workflow at `.github/workflows/trakt-smoke-test.yml` for these checks. Review its run status before treating live connectivity as verified.

## Useful service calls

Import `traktApi` from `src/services/trakt`:

- `traktApi.trendingMovies(page, limit)`
- `traktApi.trendingShows(page, limit)`
- `traktApi.popularMovies(page, limit)`
- `traktApi.popularShows(page, limit)`
- `traktApi.searchMovies(query, page, limit)`
- `traktApi.searchShows(query, page, limit)`

## Rights and product rules

- The Trakt Client ID is a public identifier. Do not add a Trakt Client Secret or OAuth refresh token to a mobile client.
- Trakt metadata must not be presented as proof that PAXI has rights to stream a title.
- Only titles with a separately verified distribution licence may have a Watch action.
- Sponsored Picks must be backed by a real sponsorship agreement and clearly labelled as sponsored.
- Standard Trakt API access may be used in ad-supported and subscription apps, subject to Trakt's API Use Policy.
- Follow current Trakt branding, attribution, caching, rate-limit and API-use requirements before production release.

Official references:
- https://developer.trakt.tv/docs/authentication-oauth
- https://developer.trakt.tv/docs/images
- https://developer.trakt.tv/docs/api-use-policy
