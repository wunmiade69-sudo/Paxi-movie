# GitHub publishing — Flutter migration

The Flutter migration is published on the dedicated branch `flutter-migration/phase5-catalogue` so the existing Expo/React Native project on `main` remains unchanged.

The archive is stored in `flutter/PAXI_FLUTTER_PHASE5.tar.gz`. Extract it, then run `flutter pub get`, `flutter analyze` and `flutter test` in the extracted `paxi_flutter` directory.

The archive excludes `env/development.json`. Copy `env/development.example.json` to `env/development.json` and fill in the appropriate Supabase project URL, publishable key and Trakt Client ID locally. Never commit local environment files, service-role keys, SMTP credentials, payment secrets, or R2 credentials.

Public repository/app link for Trakt registration: https://github.com/wunmiade69-sudo/Paxi-movie/tree/flutter-migration/phase5-catalogue

Privacy policy: https://github.com/wunmiade69-sudo/Paxi-movie/blob/flutter-migration/phase5-catalogue/PRIVACY_POLICY.md
