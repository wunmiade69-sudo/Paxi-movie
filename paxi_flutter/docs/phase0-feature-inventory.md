# PAXI Movie — Phase 0 Feature Inventory & Parity Matrix

**Source:** `paxi-movie-state-machine-upgrade-2026-11-09-1.zip`  
**Goal:** port the existing PAXI experience to Flutter/Dart without losing supported behaviours.  
**Policy:** nothing is removed unless separately approved.

## Navigation inventory

### Primary tabs

| Current route | Flutter classification | Acceptance expectation |
|---|---|---|
| Home | Port | Featured/latest rows, resume state, loading/error/empty handling |
| Discover | Port | Search, filters/catalogue navigation, pagination race protection |
| Downloads | Port | Queue, progress, pause/resume, retry, cancel, storage use |
| Me / Settings | Port | Profile, account, preferences, diagnostics entry points |

### Drawer destinations

| Current route | Flutter classification | Acceptance expectation |
|---|---|---|
| Library | Port | Device and account library view |
| Playlists | Port | Local playlists and playlist navigation |
| Favorites | Port | Existing favourites behaviour; determine local/server source per action |
| My List | Port | Account-based list with auth-aware sync |
| Private | Port | Private folder IDs and PIN-protected behaviour |
| Continue Watching | Port | Watch progress/history and cloud sync |
| Recently Watched | Port | Recent playback list |
| Pinned | Port | Pinned local entries |
| Pass / PAXI Premium | Port | Monthly entitlement display, quote and purchase |
| Admin Dashboard | Port (admin gated) | Operations and business metrics with server-authorized data |
| Admin Media Manager | Port (admin gated) | Private R2 multipart upload, attach/recover/publish flows |
| Admin Series Manager | Port (admin gated) | Series, seasons and episodes management |
| Admin Operations | Port (admin gated) | Reports/moderation, announcements, payments/activity visibility |

### Root stack / modal screens

| Current route | Flutter classification | Acceptance expectation |
|---|---|---|
| Player | Port | Secure stream, lifecycle, subtitles, progress, retry and ad integration later |
| Folders | Port | Device library album/folder browser |
| FolderVideos | Port | Folder contents and playback navigation |
| PlaylistDetail | Port | Playlist contents/actions |
| MovieDetails | Port | Metadata, artwork, access label, purchase/watch actions |
| DownloadsGuide | Port | Download instructions and limits |
| Pass | Port | Premium details and entitlement state |
| Auth | Port | Signup/login, verification and reset |
| PaymentSuccess | Port | Deep-link return then server verification; never unlock from callback alone |
| Purchases | Port | Server-derived purchase/entitlement history |
| Receipt | Port | Payment receipt display/export |
| DevDiagnostics | Port as debug-only | Redacted diagnostics; never ship sensitive diagnostics in production |

`NetworkStreamScreen` exists in the source tree but is not registered in the current root/drawer/tab navigation. It is **not assumed to be a production requirement**; record product approval before adding it to the Flutter parity scope. The current app also has a web export; retain the existing web product until a separate web migration is approved.

## Services and domain contracts to port

| Domain | Existing source responsibility | Flutter parity requirement |
|---|---|---|
| Auth/session | `api/auth`, session provider, auth-flow state machine | Auth restoration, signup email-code verification, new-device security code, password recovery, account security and profile updates |
| Device trust | `deviceIdentity`, begin/verify/trust functions | Stable install identity, challenge expiry/rate-limit, trusted-device status |
| Catalogue | `api/catalogue`, mappers, remote catalogue hook | Typed DTOs, server catalogue reads, stale request/pagination guards |
| Artwork/preview | `authorize-artwork`, `authorize-preview` | Signed private media access and publication/admin-preview rules |
| Stream | `authorize-stream`, player store | Server-authorized short-lived playback URL; Premium rules enforced server-side |
| Downloads | `api/downloads`, download store, complete-download | Authorization, quota, retries, same-request URL refresh, byte-range resume, finalization |
| Payments | `api/payments`, purchase mapping/events | Flutterwave hosted checkout, callback, server verification and idempotent fulfillment |
| Premium pass | `api/passes`, quote utility | 30-day monthly entitlement and server-derived access display |
| Admin uploads | `api/adminMedia`, uploader screen | Admin-only R2 multipart upload, part retry, final-object verification and asset attach |
| Admin operations | admin operations APIs/screens | Reports, announcements and activity with admin checks |
| User list | `api/myList`, library store | Account-based My List and local-only favourites/private/pinned separation |
| Watch state | watch progress API/store | Local resume plus remote synchronization and stale-write protection |
| Playlists | playlist store | Persisted lists, add/remove/reorder/rename semantics |
| Subtitles | subtitle parser/style store | Subtitle file loading, style preferences and playback selection parity |
| Device transfer | transfer service/screen | File import/export workflow, permissions and bounded-memory handling |
| Network stream | network stream service/screen | Pending product decision because screen is not currently routed |
| Diagnostics | app diagnostics, error boundary, developer screen | Redacted error history and app health information |
| Utilities | haptics, sleep timer, trusted clock, thumbnails | Platform-specific parity and tests |

## Local/device data migration inventory

These are current source keys/locations found in the uploaded project. They must be treated as migration inputs, not silently discarded.

| Storage | Key / location | Data | Flutter migration handling |
|---|---|---|---|
| AsyncStorage | `paxi:watch_progress` | Local playback positions | Reconcile with Supabase `watch_progress`; deterministic conflict policy |
| AsyncStorage | `paxi:favorites` | Local favourites IDs | Merge/dedupe with server-backed list where applicable |
| AsyncStorage | `paxi:private_ids` | Private folder item IDs | Preserve on-device; validate referenced files still exist |
| AsyncStorage | `paxi:pinned_ids` | Pinned IDs | Import versioned list |
| AsyncStorage | `paxi:private_playlist_ids` | Private playlist IDs | Import versioned list |
| SecureStore | `paxi_private_pin` | Private folder PIN | Migrate securely only; never copy into plain preferences/logs |
| Legacy AsyncStorage | `paxi:private_pin` | Older plain PIN key | Read only for one-time secure migration, then remove |
| AsyncStorage | `paxi:playlists` | Playlist definitions | Import and validate schema/version |
| AsyncStorage | `paxi:subtitle_style` | Subtitle preferences | Convert to typed Flutter preferences |
| AsyncStorage | `paxi:trusted_clock` | Trusted clock offset / last trusted time | Preserve tamper-aware clock semantics or re-establish securely |
| SecureStore | `paxi.device.installation-id.v1` | Install identity | Review identity continuity; do not casually rotate during migration |
| AsyncStorage | `paxi:flutterwave_pending_payment` | Pending checkout return state | Migrate only as needed; always re-verify with server |
| AsyncStorage | `paxi:paystack_pending_payment` | Legacy pending checkout state | Read as legacy fallback only; Paystack endpoints are retired |
| AsyncStorage | `paxi:remote_downloads` | Download queue metadata | Migrate records after verifying paths and authorization state |
| AsyncStorage | `paxi:active_remote_downloads` | Active transfer markers | Do not resume stale transfers until re-authorized |
| AsyncStorage | `paxi:wifi_only_downloads` (see `downloadPreferences.ts`) | Wi-Fi-only preference | Import the existing preference into a versioned Flutter settings record |
| AsyncStorage | `@paxi/app-error-history-v1` | Recent app errors | Optional diagnostic import with privacy/retention checks |
| AsyncStorage | `@paxi/app-session-v1` | Session marker for diagnostics | Do not treat as auth; migrate only if useful |
| App-private files | `${documentDirectory}paxi-downloads/` | Downloaded video and partial files | In-place upgrade and access must be tested on real Android/iOS devices |
| App-private files | `${documentDirectory}received/` | Files received through transfer feature | In-place upgrade and file access must be tested |
| SecureStore / platform keystore | Supabase session keys | Auth session tokens | Use Supabase Flutter session storage defaults unless a reviewed bridge is needed; do not log/export tokens |

**Upgrade warning:** the existing Android package and iOS bundle identifiers are `com.paxi.movieplayer`, and the deep-link scheme is `paxi-movie`. A signed in-place upgrade may preserve the OS application data sandbox, but preservation and read compatibility are not guaranteed by the framework change alone. Validate the same package/bundle ID, signing identity, storage paths, keystore/keychain access and upgrade install path. Never uninstall the old app during migration tests.

## State machines and concurrency protections

The source includes explicit or documented protections for:

- Authentication form transitions and session/profile hydration races.
- New-device email security-code challenge lifecycle.
- Discover/featured/latest catalogue pagination and stale requests.
- Checkout initialization, return, server verification and entitlement fulfillment.
- Movie access/entitlement decisions.
- Download request lifecycle, cancellation races, transient retries, signed URL refresh, byte resume and completion.
- Playback authorization, progress hydration and stream lifecycle.
- Admin upload sessions, multipart part retries, final-object verification and attachment recovery.
- Catalogue publication and series/episode integrity.
- Local persisted state hydration and account changes.

Each must become a typed Dart state model with deterministic transition tests before its screen is accepted.

## Phase 0 scope decisions

| Item | Decision |
|---|---|
| Android | Primary first release target |
| iOS | Follow after Android gates pass |
| Existing web export | Retain; separate web migration only after web scope approval |
| Supabase schema and Edge Functions | Reuse the live project; no rewrite/replay |
| Admin features | Preserve and port with database-enforced admin authorization |
| NetworkStreamScreen | Pending scope approval; not currently a registered route |
| Full movies and episodes | External licensed media; not contained in source ZIP |
| Offline files/local state | Migration bridge assessment and device upgrade tests required |
| Old React Native app | Keep available as rollback until Flutter staged rollout passes |

## Phase 0 completion gate

- All current registered tabs, drawer routes and stack routes are inventoried.
- Existing domain services/stores are mapped to Flutter features and acceptance tests.
- Local-only storage keys and private file locations are recorded.
- Unrouted/ambiguous features are flagged instead of silently added or removed.
- No production Supabase changes have been made as part of inventory.
