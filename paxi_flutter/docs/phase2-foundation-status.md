# PAXI Flutter foundation — implementation status

Date: 11 December 2026

## Workspace created

- New isolated Flutter workspace: `paxi_flutter/`.
- Legacy Expo/React Native workspace preserved separately.
- Flutter/Dart baseline: Flutter 3.50 / Dart 3.14.
- Package name `movieplayer`; reserved production identifiers `com.paxi.movieplayer`.
- `paxi-movie` deep-link scheme recorded for the auth phase.
- Supabase URL and publishable key configured in ignored `env/development.json`; no privileged key or provider secret included.

## Implemented in source

- App initialization and configuration injection.
- PAXI dark/gold theme tokens.
- Primary shell routes: Home, Explore, Downloads, My Account.
- Supabase Flutter client initialization.
- Read-only latest published catalogue query using `movies` fields verified against the live schema.
- Typed `Movie` DTO and URL validation.
- Unit test source for mapping, price/premium classification, invalid artwork URL and malformed records.
- Native-platform bootstrap script that generates Android/iOS shells in a temporary directory to avoid overwriting Dart source.

## Not yet verified

- Flutter/Dart SDK absent in execution environment.
- `flutter pub get`, `flutter analyze`, `flutter test` not run.
- Android/iOS platform shells not generated.
- Container network cannot resolve the Supabase host; no live HTTP app smoke test executed.
- Cloudflare R2 object listing/permissions/CORS and secret-presence verification unavailable through connected tools.
- Flutterwave test checkout/webhook not exercised.

## Gate status

This is a **foundation scaffold**, not a completed Phase 2 release gate. The open Phase 1 provider/configuration checks and the Flutter SDK-based checks remain explicit blockers. No production Supabase migration, Edge Function deployment, payment, storage write, or content change was made.

## Monetization security constraint discovered

The current deployed `authorize-stream` function is version 14 and issues a signed URL with a six-hour lifetime. It performs the existing published/Premium checks, but it does not implement ad-session or ad-completion verification. Client-side Google IMA alone cannot be presented as a secure access gate. Free-with-ads must remain disabled until the ad/access server contract is reviewed and implemented in a separate approved migration/function change.

## Phase 3 — design system and reusable architecture components

Status: **implementation authored; Flutter SDK verification pending**.

- Added shared `PaxiSectionHeader`, `PaxiEmptyState`, `PaxiStatusChip`, and `PaxiSurface` widgets.
- Expanded semantic text styles and standard Filled/Outlined button styles in the PAXI theme.
- Updated Discover, Downloads, and Profile placeholder screens to use a consistent responsive empty-state component.
- Added widget tests for the shared empty state and status chip.
- Kept route structure, Supabase initialization, catalogue access and production identifiers unchanged.

Acceptance checks still required on a Flutter-enabled machine: `flutter pub get`, `dart format --set-exit-if-changed lib test`, `flutter analyze`, and `flutter test`.


## Phase 4 handoff

Phase 4 authentication implementation is documented in `phase4-authentication.md`. The screen and repository code are authored; Flutter SDK analysis/tests and email/device acceptance remain pending.


## Phase 5 — catalogue discovery update

A read-only third-party metadata provider boundary and Trakt implementation have been added. Home now has Trending Movies, Trending TV Shows and Recently Added to PAXI sections; Explore supports debounced title search and Movies / TV Shows filters. Trakt artwork is cached locally rather than hotlinked. Trakt Client ID configuration is available through `TRAKT_CLIENT_ID`. The actual account-specific Client ID is still required before live provider requests can be verified. See `phase5-catalogue-discovery.md`.
