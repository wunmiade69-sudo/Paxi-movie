# PAXI Movie — Flutter foundation

This is a separate Flutter/Dart workspace created from the supplied PAXI Movie source archive. The Expo/React Native source remains unchanged in `/mnt/data/paxi_audit`.

## Baseline

- Flutter: 3.50.x (Dart 3.14.x) baseline.
- App package name: `movieplayer`.
- Production Android application ID / iOS bundle ID to preserve: `com.paxi.movieplayer`.
- Production deep-link scheme to preserve: `paxi-movie`.
- Supabase project: `xdsnggarnjxqesascjhf` (`eu-central-1`).
- Client key: Supabase publishable key only. No service-role key, Flutterwave secret, SMTP credential or R2 secret belongs in Flutter.

## Run locally

1. Install Flutter 3.50.x or newer and verify `flutter doctor`.
2. `flutter pub get`
3. `flutter test`
4. `flutter analyze`
5. `dart run tool/trakt_smoke_test.dart`
6. Generate native platform shells without overwriting the Dart source: `./tool/bootstrap_platforms.sh`. The script sets Android minSdk to 24 and disables Android backup to protect secure-storage state.
7. Run the app with the ignored development config: `flutter run --dart-define-from-file=env/development.json`.

The ignored `env/development.json` contains the Supabase project URL, Supabase publishable key and the Trakt Development Client ID. The registered Development Client ID is already configured as a development-only fallback and is also present in `env/development.example.json`. Copy the matching example config for any other environment and use that environment's own project URL, publishable key and Trakt Client ID. Before public release, create/request a separate Trakt Production app and set that Production Client ID through `TRAKT_CLIENT_ID`; production builds do not fall back to the Development ID. No Trakt Client Secret is shipped in Flutter.

## What this foundation implements

- Flutter app bootstrap and runtime configuration.
- A Free to Watch · Open Movies shelf linking to five officially published Blender open films with licence-specific attribution. These are external-source links, not PAXI-hosted streams.
- PAXI dark/gold design tokens and reusable design-system components (section headers, empty states, status chips, surfaces and button styles).
- Four primary navigation destinations matching the existing app: Home, Explore, Downloads and My Account.
- Supabase Flutter initialization against the existing PAXI project, with Auth session persistence in secure storage.
- Email/password account registration, Supabase email verification codes, new-device verification, password recovery, password change, profile updates, local sign-out and account deletion flows. User-facing auth screens refer to email codes, not OTPs; existing backend API field names remain unchanged for compatibility.
- Read-only latest-published-movies query using the existing `movies` table and its current field names.
- Typed movie model with HTTPS-only public artwork URLs.
- Initial unit tests for catalogue mapping and access labels, plus widget tests for shared design components.

## Not implemented yet

Full catalogue/search, private artwork signing, secure stream authorization, Google IMA ad breaks, Flutterwave checkout, paid download entitlements, offline download state machines, migration of device-local files/settings, and admin/media CMS remain gated phases in `PAXI_FLUTTER_MASTER_PLAN.md`. Authentication is implemented in Phase 4, but its Flutter SDK and real-device verification gates remain outstanding.

The current Supabase schema has no `free_with_ads` access field yet. This foundation does not mislabel all free movies as ad-supported. The explicit free-with-ads entitlement and advertising rules belong to the reviewed content-rights phase and will require a new additive migration plus server-side authorization design.

## Current phase status

- Phase 0: inventory documented.
- Phase 1: connected Supabase inventory audited; external provider checks remain open.
- Phase 2: Flutter foundation source authored; SDK-based verification pending.
- Phase 3: reusable design system authored; SDK-based verification and device visual review pending.
- Phase 4: authentication, email-code verification, trusted-device checks, account security and profile flows authored; SDK-based verification and live email/device acceptance pending.

## Verification status

The Dart source and project files were authored in this workspace, but this environment does not have Flutter or Dart installed and cannot resolve the Supabase host from its network. Therefore `flutter pub get`, `flutter analyze`, `flutter test`, Android/iOS platform generation and a live application connection test are **not yet verified**. Do not distribute this as a release build.

## Free to Watch and Sponsored Picks

The Home screen includes a small open-film collection (Big Buck Bunny, Sintel, Tears of Steel, Elephants Dream and Spring). Each item links to the official Blender project/watch page and its licence evidence. PAXI shows the creator attribution and the exact CC licence. These titles are not PAXI-exclusive content, and the creators are not PAXI sponsors or endorsers. The app does not apply PAXI DRM or download controls to these links. See `docs/free-open-films.md` before changing how this content is delivered.

Sponsored Picks are a separate placement type and must not be used unless a real sponsor agreement exists.

## Movie and TV discovery API

PAXI uses Trakt's read-only API for Trending Movies, Trending TV Shows and title search. Add `TRAKT_CLIENT_ID` to `env/development.json` and pass the same value via your production build configuration. Artwork is downloaded into the app's support directory instead of hotlinked. This metadata API does not provide video playback; playable titles must still be published in the PAXI library and authorized by the PAXI backend.


## Trakt discovery and free films

The development build is configured with the registered Trakt Development Client ID. Trakt powers read-only Trending Movies, Trending TV Shows and search in Home / Explore. Movie-only and TV-only filters use their matching search endpoints; All search includes both media types. Trakt metadata is discovery-only and never grants PAXI playback or download access.

Before public launch, obtain the separate Trakt Production Client ID and pass it as `TRAKT_CLIENT_ID` at build time. A production build does not fall back to the development Client ID. Never add a Trakt Client Secret to Flutter.

The Free to Watch shelf contains five open-licensed Blender Foundation films and opens official watch/source pages outside PAXI. These are not sponsored titles. Sponsored Picks require a real sponsor agreement and must be clearly labelled.

Verify the live Trakt integration with `dart run tool/trakt_smoke_test.dart`; then run `flutter pub get`, `dart format --set-exit-if-changed lib test tool`, `flutter analyze`, and `flutter test`.
