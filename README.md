# PAXI Movie

PAXI Movie is being migrated from Expo / React Native to Flutter in parallel. The existing Expo application remains available as a rollback baseline; the Flutter workspace is delivered separately and must be added as `paxi_flutter/` before it is part of this repository's source tree.

## Current branch work

- Trakt read-only discovery integration in the existing Expo app (Home / Explore).
- The Flutter Phase 5 handoff archive includes the full Flutter workspace, Trakt client, media-aware movie/TV search, locally cached posters, Home / Explore catalogue UI, the Free to Watch open-film shelf, tests and documentation.

## Add the Flutter workspace

Download `PAXI_FLUTTER_PHASE5_INTEGRATED.zip` from the ChatGPT project handoff, extract it at the repository root, and commit the resulting `paxi_flutter/` folder and `.github/workflows/paxi-flutter-integration.yml` to this branch. The archive keeps the Flutter app under its own `paxi_flutter/` folder and does not overwrite the existing Expo app.

Once that folder is committed, the Flutter GitHub Actions workflow will run package resolution, formatting, analysis, Flutter tests and live Trakt endpoint smoke tests.

## Run the existing Expo app

1. Install Node.js 22 or newer.
2. Run `npm install`.
3. Run `npx expo start --dev-client`.

The Expo Trakt smoke test remains available with `npm run test:trakt`.

## Run the Flutter app

From `paxi_flutter/`:

```bash
flutter pub get
dart format --set-exit-if-changed lib test tool
flutter analyze
flutter test
dart run tool/trakt_smoke_test.dart
flutter run --dart-define-from-file=env/development.json
```

Copy `env/development.example.json` to ignored `env/development.json` and fill in the existing Supabase project URL and publishable client key. The Trakt Development Client ID is already present. Do not place any Supabase service-role, Trakt Client Secret, SMTP, Flutterwave or R2 secret in Flutter or Git.

## APIs and content rights

Trakt provides discovery metadata and artwork only. It does not provide movie files or grant streaming rights. PAXI must only offer playback and downloads for media published by PAXI and authorized by the backend.

The separate Free to Watch shelf links to official open-film sources and displays the relevant license and attribution. These films are not PAXI-sponsored titles. Sponsored Picks require a genuine sponsor agreement and verified content rights.

See `paxi_flutter/docs/phase5-integration-acceptance.md` for the Flutter acceptance gates and `PRIVACY_POLICY.md` for the current privacy-policy draft. Complete all owner details before public release.

PAXI Movie uses Trakt but is not endorsed or certified by Trakt.
