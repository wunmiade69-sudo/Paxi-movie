# PAXI Movie Player (React Native / Expo)

A React Native port of the original Kivy PM Player, plus the V2 feature set
(automatic library, favorites, private folder, PiP, gestures, audio tracks,
sleep timer, repeat/shuffle, screenshots, Chromecast, and URL/FTP streaming).

## Why React Native + Expo Dev Client (not plain "Expo Go")

Most of the V2 features (media library scanning, PiP, Chromecast, real TCP
sockets for phone-to-phone transfer, system volume control) need native
modules that **aren't included in the vanilla Expo Go app**. So this project
uses Expo's **dev client** workflow: you build one custom "Expo Go, but with
our native modules baked in" APK once, then every day after that you just run
Metro and reload JS instantly — same fast loop Expo Go gives you, but with
the extra native code available.

## Project layout

```
App.tsx                     entry point
app.json                    Expo config (permissions, native plugins)
src/
  screens/                  Library, Player, Favorites, Private, Transfer, Network
  components/               GestureOverlay, TransferRow
  services/                 library, favorites/private (in libraryStore), subtitles,
                             transfer (WiFi send/receive), sleepTimer, cast, networkStream (FTP)
  store/                    zustand stores: libraryStore, playerStore
  types/                    shared TS types
```

`src/services/subtitles.ts` and `src/services/transfer.ts` are direct ports
of `subtitles.py` and `network_transfer.py` — same `.srt` parsing logic and
the exact same wire protocol for phone-to-phone transfer (8-byte length +
filename + 8-byte size + bytes), so this app can even talk to the old Python
version if you ever run both on the same WiFi.

## 1. First-time setup in Termux

```bash
pkg update -y && pkg upgrade -y
pkg install nodejs-lts git -y
npm install -g eas-cli

cd ~
# copy/unzip this project here, e.g. ~/paxi-movie-rn
cd paxi-movie-rn
npm install
```

## 2. Build the dev-client APK (do this once, and again only when you add a
   new native module)

This step needs a real Android build, which Termux alone can't do — use
Expo's free cloud build service (EAS) instead of installing Android Studio:

```bash
eas login          # create a free Expo account if you don't have one
eas build:configure
eas build -p android --profile development
```

When it finishes, EAS gives you a download link. Install that APK on your
phone like any other APK (enable "install unknown apps" for your browser).
That APK *is* your custom "Expo Go" — open it whenever you want to test.

## 3. Daily development loop in Termux

```bash
cd ~/paxi-movie-rn
npx expo start --dev-client
```

This prints a QR code / URL. Open the dev-client APK on your phone, it'll
connect to Metro over your WiFi, and every save you make in Termux reloads
instantly on the phone — this replaces `python main.py` from the old workflow.

## 4. Building a release APK / Play Store bundle

```bash
# Installable APK for sideloading / testing
eas build -p android --profile preview

# Play Store-ready .aab
eas build -p android --profile production
```

You'll need an `eas.json` (created by `eas build:configure`) with `preview`
(APK) and `production` (AAB) profiles — EAS's defaults are fine to start.
Play Store submission itself needs a Google Play Console developer account
($25 one-time) and a signed app listing — EAS can also submit for you via
`eas submit -p android` once you've set that up.

## Feature notes — what's fully working vs. what needs another step

| Feature | Status |
|---|---|
| Playback, playlist, prev/next, seek, volume, fullscreen | ✅ ported, works in dev client |
| Subtitles (.srt, auto-detect + manual pick) | ✅ ported |
| Playback speed | ✅ (uses `react-native-video`'s public `rate` prop — more reliable than the old private-attribute hack) |
| Phone-to-phone send/receive | ✅ same protocol as before, over `react-native-tcp-socket` |
| Automatic video library | ✅ via `expo-media-library` |
| Favorites | ✅ AsyncStorage-backed |
| Private folder | ✅ PIN-gated list; **hides from the UI but doesn't encrypt the file on disk** — see comment in `libraryStore.ts` for the follow-up if you need true at-rest encryption |
| Picture-in-Picture | ✅ Android only (that's also true of MX Player/VLC) |
| Gesture controls | ✅ brightness/volume/seek zones in `GestureOverlay.tsx` |
| Audio track selection | ✅ when the video file has multiple tracks |
| Sleep timer | ✅ |
| Repeat & shuffle | ✅ |
| Screenshot from video | ✅ saves to gallery via `expo-media-library` |
| Cast to TV — Chromecast | ⚠️ code is in place (`services/cast.ts`) but **needs the dev-client rebuild** (step 2) before it'll do anything, since it's a native module |
| Cast to TV — DLNA | ❌ not implemented — no maintained RN library exists for this; see the comment at the top of `services/cast.ts` for the realistic path (native Android module) |
| Network streaming — direct URL | ✅ works immediately, no extra setup |
| Network streaming — FTP | ✅ basic client (list + download a file, then play), see `services/networkStream.ts` |
| Network streaming — SMB | ❌ not implemented — SMB2/3 needs a native library; see comment in `services/networkStream.ts` |

## Assets

`assets/icon.png` and `assets/adaptive-icon.png` are placeholder solid-color
1024×1024 PNGs — swap them for your real PAXI branding before you build for
the Play Store.
