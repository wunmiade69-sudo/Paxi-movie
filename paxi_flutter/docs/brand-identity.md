# PAXI Movie brand assets

The PAXI mark is a gold film-strip/play monogram.

- Display name: PAXI Movie
- App mark: `assets/brand/paxi_icon.png`
- Brand ground: `#08080A`

## Regenerate native app icons and splash screens

Run from `paxi_flutter/`:

```bash
flutter pub get
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

GitHub Actions runs both generators before formatting, static analysis, widget tests and Trakt smoke checks.
