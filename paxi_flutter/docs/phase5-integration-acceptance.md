# PAXI Flutter Phase 5 — Integration acceptance

## Included

- The registered Trakt Development Client ID is wired as a development-only default in `AppConfig.fromEnvironment()`.
- Production builds do not fall back to the Development ID. They must receive the separate Trakt Production Client ID through `TRAKT_CLIENT_ID`.
- Home reads Trending Movies and Trending TV Shows from Trakt.
- Explore searches Movies, TV Shows or both. The selected Movies/TV Shows filter chooses the matching API endpoint. All search interleaves both endpoint result lists so one type cannot crowd out the other.
- Trakt metadata is read-only discovery data. It does not create a PAXI movie record, grant viewing rights, authorize streaming or unlock a download.
- Trakt poster and backdrop artwork is downloaded and cached locally before display. Trakt image CDN URLs are not placed directly in image widgets.
- The Trakt non-endorsement notice and attribution link are displayed in the app.
- The external Free to Watch shelf has been removed; Home no longer sends users outside PAXI for movie playback.
- Published PAXI movies expose a download action only when `download_asset_id` is present. The client invokes the deployed JWT-protected `authorize-download` Edge Function and stores the returned protected media response in app-private storage. R2 keys and credentials remain server-side.

## Live checks

Run from `paxi_flutter/`:

```sh
dart run tool/trakt_smoke_test.dart
```

The script checks trending movies, trending shows, movie search, TV-show search and combined search. It does not print the Client ID.

Run the Flutter acceptance checks:

```sh
flutter pub get
dart format --set-exit-if-changed lib test tool
flutter analyze
flutter test
```

The repository-level GitHub Actions workflow `/.github/workflows/paxi-flutter-integration.yml` runs these checks and the live Trakt smoke test when the Flutter project folder is committed to the `flutter-migration/phase5-catalogue` branch.

## Not claimed complete

The authoring environment has no Flutter or Dart SDK and cannot reach `api.trakt.tv`. Therefore Flutter formatting, analysis, unit/widget test execution, live Trakt responses, Android device UI checks, and offline poster-cache acceptance are still pending. Use the above local/CI evidence before marking Phase 5 verified complete.

Public Trakt Development apps are for the owner and invited testers (up to 16 additional users). Obtain the separate Production app ID before release to the public.
