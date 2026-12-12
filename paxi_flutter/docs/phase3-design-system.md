# PAXI Flutter — Phase 3 design system

Status: implementation authored; automated Flutter verification pending because the current execution environment has no Flutter/Dart SDK.

## Design decisions

- Dark cinematic surfaces with restrained PAXI gold accent.
- Semantic text hierarchy in the app theme.
- Shared button geometry and input styling.
- Reusable section heading, empty-state, status-chip and surface primitives.
- Empty states use bounded content width and centered layout to remain readable on narrow and wide screens.
- Existing navigation routes and backend code are unchanged.

## Files added or updated

- `lib/core/widgets/paxi_components.dart`
- `lib/core/theme/paxi_theme.dart`
- `lib/features/discover/discover_page.dart`
- `lib/features/downloads/downloads_page.dart`
- `lib/features/profile/profile_page.dart`
- `test/paxi_components_test.dart`

## Verification gate

Run in Flutter 3.50 / Dart 3.14 environment:

```sh
flutter pub get
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
```

Do not mark Phase 3 verified until all commands pass and the screen layouts are inspected on at least one Android phone-sized emulator and one larger viewport.
