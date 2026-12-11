# PAXI Movie

PAXI Movie is a media player project being migrated from Expo / React Native to Flutter. The existing application source in this repository branch is still the Expo / React Native app; the Flutter workspace has not yet replaced this app in the repository. The original `main` branch is kept separate.

## Current branch work

This development branch adds Trakt-powered discovery to the existing app:

- Home shelves for Trending Movies and Trending TV Shows.
- Explore tab with movie / TV filters and search.
- Trakt metadata including years, ratings, synopsis, genres and runtimes.
- Local poster caching for Trakt artwork.
- Live API smoke-test script and GitHub Actions workflow.

## Run the current Expo app

1. Install Node.js 22 or newer.
2. Run `npm install`.
3. Run `npx expo start --dev-client`.
4. For Android, start an installed development build and open the project.

## Verify Trakt connectivity

Run:

```bash
npm run test:trakt
```

The script checks trending movies, trending TV shows, movie search and TV-show search through the public Trakt API. It uses the public Client ID in `src/config/trakt.ts` unless overridden by `EXPO_PUBLIC_TRAKT_CLIENT_ID`.

## APIs and content rights

Trakt provides discovery metadata only. It does not provide movie files or grant streaming rights. PAXI must only offer playback for content it is authorized to distribute and its backend allows.

Open-licensed films must be kept in a separate Free to Watch collection with attribution and licence information. Open-licensed titles are not sponsored titles. Sponsored Picks require a genuine sponsor agreement.

## Privacy

See [PAXI Privacy Policy](PRIVACY_POLICY.md). This is a publication draft; the operator must fill in its legal name, monitored privacy email and service website before public release.

## Trakt app registration

PAXI uses a read-only Trakt application for public discovery. See https://developer.trakt.tv/docs/create-an-app.

PAXI Movie is not endorsed or certified by Trakt.
