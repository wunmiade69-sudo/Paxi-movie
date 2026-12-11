# PAXI Movie — Flutter migration

PAXI Movie is being migrated from Expo/React Native to Flutter. This branch keeps the existing app on `main` untouched while the Flutter implementation is reviewed.

## Current Flutter work

The current development snapshot is shared with the maintainer as a downloadable workspace archive. It includes Supabase email-code authentication, the PAXI dark/gold design system, Home / Explore / Downloads / My Account navigation, Trakt read-only metadata discovery, and a Free to Watch shelf linking to open films with attribution and licence links.

## Local setup

1. Install Flutter 3.50.x or newer.
2. Copy `env/development.example.json` to `env/development.json`.
3. Add the Supabase project URL, Supabase publishable key and Trakt Client ID.
4. Run `flutter pub get`, `flutter analyze`, and `flutter test`.
5. Run with `flutter run --dart-define-from-file=env/development.json`.

Never commit `env/development.json`, Supabase service-role keys, SMTP credentials, Flutterwave secrets or R2 credentials.

## APIs and content rights

Trakt is for movie and TV metadata only. It does not provide movie files or grant playback rights. PAXI playback is available only for content PAXI is authorized to distribute and the backend permits.

The open-film shelf links to official Blender Foundation pages and displays attribution/licence information. Open-licensed films are not PAXI-sponsored titles. Sponsored Picks require a genuine sponsor agreement.

## Privacy

See [PAXI Privacy Policy](PRIVACY_POLICY.md). This is a publication draft; the operator must fill in its legal name, monitored privacy email and service website before public release.

## Trakt registration

Use this public repository as the app/project URL when registering a read-only Trakt application:
https://developer.trakt.tv/docs/create-an-app

PAXI Movie is not endorsed or certified by Trakt.
