# PAXI MOVIE — Flutter & Dart Master Development Plan

**Plan date:** 11 December 2026  
**Project:** PAXI Movie Flutter Edition  
**Source baseline:** `paxi-movie-state-machine-upgrade-2026-11-09-1.zip`  
**Primary target:** Android first; iOS after Android release gates pass  
**Web target:** retain the current web experience until Flutter Web is separately scoped and accepted  
**Migration approach:** parallel rebuild, backend reuse, feature parity, controlled release

---

## 0. Mission and non-negotiable rules

Build PAXI Movie as a maintainable Flutter/Dart mobile application while preserving the existing product, backend contracts, security controls, payment behaviour, movie entitlements and user data wherever technically possible.

### Rules that govern every phase

1. **One phase at a time.** Do not start a later phase while the current phase has open acceptance failures.
2. **No silent scope changes.** Record any new feature, removed feature or changed behaviour in the decision log before implementation.
3. **Backend first means backend contracts first—not a backend rewrite.** Reuse the existing Supabase project, PostgreSQL database, Edge Functions, Cloudflare R2 and Flutterwave flow unless an evidence-based change is approved.
4. **No blind deployment.** Do not bulk-run migrations or bulk-deploy Edge Functions from the ZIP. Reconcile local files against the connected project before any backend deployment.
5. **The server is authoritative.** The mobile UI never grants Premium, purchase, streaming or download access by itself.
6. **No secrets in Flutter.** Supabase service-role keys, Flutterwave secret keys, R2 credentials, webhook secrets and signing credentials stay in server-side secrets or secure build systems.
7. **Rights before publishing.** A title cannot be published as free-with-ads unless PAXI has documented commercial streaming and advertising rights for the relevant territories and dates.
8. **Evidence before “complete.”** A feature is complete only when its code, automated tests, integration checks, device tests (where relevant), and acceptance checklist pass.
9. **Keep a rollback route.** Keep the existing React Native/Expo release available until the Flutter release has passed staged rollout.
10. **Do not claim an untested release is production-ready.** Record exactly which tests and live integrations have and have not been run.

## 1. Current source baseline and constraints

The supplied ZIP is an **Expo / React Native / TypeScript** application, not a Flutter application. Its `package.json` identifies Expo SDK 54, React Native 0.81.5, TypeScript, Zustand, Supabase JS and `react-native-video` 6.7.0. It also contains an Expo web export target, so the existing web experience must be explicitly classified in Phase 0 rather than silently abandoned.

The source contains, among other components:

- Authentication, sign-up verification, signup email verification code / new-device email security code and recovery-code reset.
- Session restoration and profile hydration with race guards.
- Discover/catalogue, pagination, featured/latest content, movie details and artwork signing.
- Player controls, playback progress, subtitle preferences, sleep timer and secure stream authorization.
- Favourites, My List, library, playlists, folders, private-folder lock and local preferences.
- Downloads with authorization, retry, resume, cancellation handling, local persistence and server finalization.
- Premium pass/quote/promo and single-film download purchase flows.
- Flutterwave hosted checkout, transaction verification, webhook and deep-link return.
- Admin media upload, private R2 multipart upload, movie/series/season/episode publishing and admin operations.
- Announcements, moderation/payment insights and diagnostics.

### Backend baseline recorded by the supplied 9 November implementation notes

The ZIP's latest implementation status reports 29 recorded database migrations and 18 active Edge Functions. It also says the deployment depends on external provider secrets and end-to-end tests that were not all demonstrated by source packaging. Other notes in the same archive warn that certain local Edge Function files differ from the deployed versions and that historical SQL files under `supabase/archive_unapplied/` are not to be run blindly.

**Required action:** treat these as source-reported status, not a fresh verification of the live project. Phase 1 must reconcile the actual connected Supabase project, migration history, function versions, configuration and secrets status before any deployment.

### Existing app identity to preserve for production upgrade

The uploaded `app.json` records:

- Android application ID: `com.paxi.movieplayer`
- iOS bundle ID: `com.paxi.movieplayer`
- URL scheme: `paxi-movie`
- App name: `PAXI Movie`

Preserve these production identifiers and the original store signing credentials when replacing the app. Use separate development/staging identifiers for side-by-side testing. Do not assume signing keys or store credentials are included in the ZIP.

### Platform and media-scope warning

The supplied source has a web export target, but the proposed Flutter Google IMA plugin supports Android and iOS, not Flutter Web. The mobile migration is Android-first, then iOS. Keep the existing web application available until a separate Flutter Web parity and browser-advertising plan is approved. The source handover also says cloud transcoding, HLS packaging and DRM are not currently provided. These are not included in the first migration unless separately approved and designed. A standalone network/FTP streaming screen exists in source but is not registered in current navigation; it must be explicitly classified in the parity matrix rather than assumed to be a supported production feature.

### Data migration warning

Supabase-backed account data can be read by the Flutter application once contracts are implemented. React Native local storage, local preferences, cached media and downloaded files do **not** automatically become Flutter data. The data audit must identify which information is already synced to Supabase and which is only on the device. Decide whether to build a one-time legacy import bridge or require a clean re-download of offline files; never promise offline-file migration until tested on real devices.

---

## 2. Approved technical baseline

Use Flutter's stable channel and a reproducible Dart SDK. At plan creation, Flutter 3.50 / Dart 3.14 is the current stable release family reported by the official Flutter release notes.

Initial package candidates (resolve and lock compatible stable versions in Phase 2; do not blindly copy versions into production):

| Responsibility | Package / technology | Notes |
|---|---|---|
| App framework | Flutter / Dart | Android first; iOS follow-up |
| State management | `flutter_riverpod` | Feature state, async state, testable repositories |
| Navigation | `go_router` | Auth redirects, nested navigation, deep links |
| Backend | `supabase_flutter` | Supabase Auth, database, Edge Functions |
| Video | `video_player` | Native playback surface and stream events |
| Video ads | `interactive_media_ads` | Google IMA for Android/iOS and VAST ad tags |
| Secure local storage | `flutter_secure_storage` or approved equivalent | Tokens/secrets that belong on-device only; never server credentials |
| App preferences | typed local persistence layer | Versioned keys and migrations |
| Deep links | Flutter app-link/deep-link support | Preserve `paxi-movie://` callback behaviour |
| Tests | Flutter test + integration test | Unit, widget, integration and device acceptance |

The latest package pages checked on 11 December 2026 listed these candidate versions: `flutter_riverpod` 3.5.0, `go_router` 18.2.0, `supabase_flutter` 2.18.4, `video_player` 2.14.1 and `interactive_media_ads` 0.3.0+18. Resolve compatibility against Flutter 3.50/Dart 3.14 and supported Android/iOS deployment targets before locking. The IMA Flutter plugin currently documents Android SDK 24+ and iOS 13+, and does not support Google Dynamic Ad Insertion or background-audio ads through that plugin. If those capabilities become requirements, treat them as a separate architecture decision.

### Proposed project architecture

Use a feature-first structure with clear separation between presentation, application/state, domain and data layers:

```text
paxi_flutter/
  android/
  ios/
  assets/
  lib/
    main.dart
    app/
      app.dart
      router.dart
      bootstrap.dart
    core/
      config/
      errors/
      network/
      security/
      storage/
      theme/
      utils/
      widgets/
    shared/
      models/
      services/
      components/
    features/
      auth/
      home/
      catalogue/
      movie_details/
      playback/
      advertising/
      entitlements/
      payments/
      downloads/
      library/
      favourites/
      playlists/
      private_folder/
      series/
      admin/
      settings/
      diagnostics/
  test/
  integration_test/
  docs/
  pubspec.yaml
```

Repository classes own remote/local data access. Riverpod providers expose state to screens. Widgets do not call Supabase tables or Edge Functions directly. Typed models and explicit state machines are used for critical flows.

---

## 3. Phase-by-phase implementation sequence

Each phase must produce the listed deliverables and pass its exit gate before work advances.

### Phase 0 — Scope freeze and project control

**Tasks**
1. Confirm this master plan as the governing scope.
2. Create a feature parity matrix for every current screen, service, store, Edge Function and user-visible workflow.
3. Create a decision log and change log.
4. Record release targets: Android first, iOS second; confirm minimum supported OS/device targets.
5. Record whether the current admin screens must also be Flutter screens or whether the admin experience may remain on its current supported platform during initial launch. Default for parity is to retain all admin functionality; do not remove it silently.
6. List every existing user-data category: server-side profile, watch progress, purchases, entitlements, favourites/My List, playlists, settings, private-folder data, active downloads and completed offline files.
7. Decide which local-only data must migrate and which can safely be re-created or re-downloaded.

**Deliverables**
- Approved scope and screen inventory.
- Feature parity matrix with owner and test method.
- Decision log and risk register.
- User-data migration policy.

**Exit gate**
- Every existing feature is classified as `port`, `retain existing`, `defer with approval` or `remove with approval`.
- No unknown critical payment, entitlement, streaming or download behaviour remains.

### Phase 1 — Backup, repository and live backend audit

**Tasks**
1. Preserve the uploaded ZIP unchanged and create a working copy in version control.
2. Create separate branches for the Flutter baseline and backend contract documentation.
3. Record the current production package/bundle identifiers, signing arrangements, app-link scheme and store version.
4. Reconcile current Supabase migration history with the SQL migrations in the ZIP.
5. Reconcile the deployed Edge Function names, versions, JWT settings and behaviour against local source.
6. Inspect RLS policies, public grants, server-only RPCs and admin-role checks.
7. Confirm Cloudflare R2 bucket privacy, signing behaviour, CORS requirements and least-privilege read/write credentials.
8. Confirm Flutterwave hosted checkout, webhook, verification and redirect configuration in test mode.
9. Do not print, export or place secret values in source control. Record only whether each required secret is configured.
10. Run current React Native release checks where the environment allows, so known pre-migration failures are documented.

**Deliverables**
- Backend contract inventory.
- Deployment drift report.
- Secrets/configuration checklist (presence only, never secret values).
- Current app baseline test report.

**Exit gate**
- We know which deployed backend behaviour is authoritative.
- No migration or Edge Function is changed merely because its local file exists in the ZIP.
- Critical backend contracts are documented and backed by staging tests or explicitly marked unverified.

### Phase 2 — Flutter project foundation and build pipeline

**Tasks**
1. Install the approved stable Flutter/Dart SDK and record exact versions.
2. Create the Flutter project in a new directory; do not overwrite the React Native application.
3. Configure development, staging and production environments.
4. Use separate app identifiers for development/staging; reserve `com.paxi.movieplayer` for production.
5. Preserve the `paxi-movie` production deep-link scheme and map it into Flutter routing.
6. Configure app icon, splash screen, dark theme baseline, app name, permissions and privacy strings.
7. Set up dependency resolution, committed lockfile, formatting, static analysis and tests.
8. Set up CI checks: format, analyze, unit tests, widget tests and Android build.
9. Add safe runtime configuration for Supabase URL and publishable key; keep all server secrets out of the client.
10. Build and install a blank Flutter development APK on at least one physical Android device.

**Deliverables**
- Compiling Flutter project.
- Development/staging/production configuration.
- CI pipeline and build instructions.
- Initial design tokens and app shell.

**Exit gate**
- `flutter analyze` passes.
- `flutter test` passes.
- Development APK installs, opens, survives restart and connects only to the intended staging configuration.

### Phase 3 — Shared architecture, theme and navigation

**Tasks**
1. Implement the app bootstrap and Supabase client initialization.
2. Add Riverpod provider setup and repository dependency injection.
3. Add GoRouter route definitions, auth redirects, nested navigation and unknown-route handling.
4. Implement shared loading, empty, offline, error, retry, confirmation and success states.
5. Build reusable movie poster, hero banner, content row, buttons, cards, dialogs and form controls.
6. Recreate the PAXI dark visual system, typography, spacing, colour tokens and responsive layouts.
7. Add structured diagnostics/logging with personal data and tokens redacted.
8. Add app lifecycle handling and cancellation/disposal rules for asynchronous tasks.
9. Define typed state-machine conventions: explicit states, allowed transitions, stale-request protection, cancellation and tests.

**Deliverables**
- Reusable design system.
- Stable navigation shell.
- Shared error/loading/empty state components.
- Architecture and state-management conventions.

**Exit gate**
- Navigation tests pass.
- Theme and shared components render correctly on small and large Android screens.
- No direct network/backend calls are made from presentational widgets.

### Phase 4 — Authentication, account and device verification

**Features to port**
- Sign up and sign in.
- Email verification and signup code.
- Password reset and recovery-code flow.
- New-device email security code.
- Trusted-device registration and device challenge expiry.
- Session restore, profile hydration, sign out and account deletion.

**Tasks**
1. Map every current auth request and response to the existing Supabase functions/contracts.
2. Port form states to explicit Dart state machines.
3. Subscribe to auth events before restoring sessions and guard stale profile results after account switches.
4. Treat trusted-device challenge IDs and local device IDs as identifiers only, never proof of authorization.
5. Add explicit expired, incorrect, consumed, throttled and resend-code states.
6. Preserve current server-side verification, expiry and rate limits.
7. Test account switching, expired sessions, no network, app restart and concurrent auth events.

**Exit gate**
- Existing user can sign in and sign out.
- New user can register and verify email.
- Recovery and trusted-device flows pass on a physical device.
- A stale session response cannot overwrite a newly signed-in account.

### Phase 5 — Catalogue, discovery and movie details

**Features to port**
- Home/Discover, featured and latest rails, search and categories.
- Catalogue pagination and refresh.
- Movie detail, artwork, metadata, cast/genre fields where available.
- Series, seasons and episode listings.
- Continue Watching and recently watched entry points.

**Tasks**
1. Map existing catalogue database fields and API mappers to Dart models.
2. Implement catalogue repositories and paginated Riverpod providers.
3. Preserve stale-request and duplicate-pagination protections.
4. Use the existing authorized artwork-signing path for private artwork.
5. Implement retry, empty and offline states.
6. Add a metadata-provider adapter boundary so external metadata providers can be changed without rewriting the UI.
7. Do not treat metadata APIs as movie-stream providers.

**Exit gate**
- Catalogue rows match the backend's published content.
- Pagination/search/category changes do not append stale results.
- Private artwork is not exposed through an unprotected object URL.

### Phase 6 — Content rights, access types and free movie policy

**Purpose**
Establish the legal and server-authoritative rules for free-with-ads, Premium and paid-download content before integrating ads.

**Tasks**
1. Review current database access columns, entitlement functions and `authorize-stream` / `authorize-download` behaviour.
2. Map existing rules before proposing additive schema changes.
3. Define product access classes:
   - `free_with_ads`: approved ad-supported streaming title.
   - `premium`: streaming requires active PAXI Premium entitlement; playback is ad-free.
   - `paid_download`: one-off purchase retains its existing one-title/one-completed-download rules; it must not accidentally become an ongoing stream entitlement.
   - `preview`: continue using the separate preview authorization rules.
4. Create a title-level rights register: rights holder, source, licence/contract reference, commercial streaming permission, advertising/monetization permission, territories, start/end dates, attribution and takedown contact.
5. Block publication of a free-with-ads title if commercial advertising and streaming rights are not verified.
6. Evaluate metadata APIs separately from video rights. TMDB's developer API is free for non-commercial projects; a revenue-generating project needs a commercial licence. Do not use its free developer access for PAXI's commercial app without approval.
7. Select a video source only when PAXI has documented rights to stream and monetize the actual video in the target territory.
8. Use an additive, reviewed migration only if the existing schema cannot represent the approved access model.

**Default business policy**
- Free titles: pre-roll ad where available; configurable mid-roll for longer content.
- Premium titles: no ads.
- Ad no-fill/technical failure: retry once, then use a documented fallback policy so users are not trapped in an endless loading screen. Record the no-fill/error separately; never falsely count an ad as completed.
- Paid-download products: keep the current authorization and finalization rules.

**Exit gate**
- Access decision table is approved.
- Every initial free movie has documented commercial rights.
- Backend tests prove the client cannot grant itself an entitlement.

### Phase 7 — Entitlements, Premium and Flutterwave payments

**Features to port**
- Pass/pricing screen and server-generated quotes.
- Promo validation.
- Flutterwave checkout, deep-link return and transaction verification.
- Premium entitlement display and single-title download purchase.
- Receipts, payment history and payment status.

**Tasks**
1. Port the existing payment request and response contracts without changing transaction semantics.
2. Call the existing server-side Flutterwave initialization function to create hosted checkout.
3. Open the returned hosted checkout URL using an approved external browser/in-app-browser flow.
4. Receive the `paxi-movie://` deep link and treat it only as a return signal.
5. Call the authenticated server verification function; never grant an entitlement from query parameters or a client callback.
6. Preserve webhook verification, transaction ID/reference, exact amount/currency checks and idempotent entitlement fulfillment.
7. Preserve server-authoritative Premium quotes and promo validation.
8. Test success, failure, cancel, pending, delayed webhook, duplicate webhook, replay, mismatch and app-closed return cases.

**Exit gate**
- Flutterwave test-mode purchase grants only the correct entitlement once.
- Invalid, pending, duplicate or mismatched payments never grant access.
- Existing production payment history is not rewritten.

### Phase 8 — Secure video playback

**Features to port**
- Player screen and controls.
- Secure stream authorization and signed URL renewal.
- Play/pause/seek, playback progress and Continue Watching.
- Full-screen/orientation, brightness/volume, sleep timer and subtitle preferences.
- Loading, buffering, locked, expired URL, ended and playback error states.

**Tasks**
1. Integrate `video_player` behind a PAXI playback service/controller.
2. Request stream access from the existing `authorize-stream` Edge Function.
3. Keep R2 credentials private; the client receives only the server-authorized playback response.
4. Refresh expired stream authorization through the approved server path; do not embed long-lived public R2 URLs.
5. Model playback lifecycle explicitly and dispose/release native resources correctly.
6. Sync watch progress with stale-write protection and account ownership.
7. Test app background/foreground, screen lock, network loss, seek, rotation, player disposal, token expiry and repeated play sessions.
8. Preserve current access rules for free, Premium, paid-download and preview content.

**Exit gate**
- Authorized users can play the correct title.
- Unauthorized users cannot obtain a restricted stream.
- Expired URLs recover without bypassing server authorization.
- Playback works on supported physical Android devices without fatal native crashes.

### Phase 9 — Google IMA advertising

**Tasks**
1. Create/verify the advertising account, app registration and approved ad units/VAST tags.
2. Keep test ad tags for development and staging; never mistake test ads for production monetization.
3. Integrate `interactive_media_ads` as a separate advertising service around the player.
4. Implement ad states: not requested, requesting, loaded, playing, paused, completed, no-fill, skipped, error and cancelled.
5. Implement pre-roll first; add configurable mid-roll after pre-roll and content playback are stable.
6. Define frequency caps, ad cooldown, minimum content interval and rules for seeking around breaks.
7. Ensure Premium content never requests ads.
8. Ensure paid-download entitlements do not accidentally unlock ad-free streaming.
9. Add privacy/consent handling required by the ad network and applicable regions before personalized ads are requested.
10. Track ad request, fill/no-fill, start, quartiles, completion and error without collecting unnecessary personal data.
11. Test no-fill, timeout, offline, user backgrounding, ad skip, ad completion, player disposal and ad/content audio transitions.
12. Keep the fallback policy from Phase 6; an ad failure must not silently become an ad completion event.

**Exit gate**
- Test pre-roll plays before eligible free content.
- Mid-roll plays only at configured breakpoints.
- Premium playback is ad-free.
- Ad failure, cancellation and no-fill states are handled correctly.
- No production ad unit is used in automated test traffic.

### Phase 10 — Library, favourites, playlists and local privacy

**Features to port**
- My List/favourites.
- Library and playlists.
- Folder views and private-folder lock.
- Recently watched and Continue Watching.
- Player preferences and local appearance settings.

**Tasks**
1. Separate server-synced data from device-only data.
2. Preserve account ownership and RLS for server-synced collections.
3. Add versioned local-storage schemas and defensive parsing.
4. Migrate eligible settings/local metadata from the legacy app where feasible.
5. Rebuild the private-folder PIN/biometric flow with clear limits: a UI lock is not media encryption.
6. Preserve background/blur lock behaviour and explicitly decide whether inactivity timeout is added.
7. Add backup/recovery behaviour for local data where supported.

**Exit gate**
- Favourites, lists and history survive sign-out/sign-in on the correct account.
- Corrupted local preferences do not crash the app.
- Private-folder access locks on the expected lifecycle events.

### Phase 11 — Downloads and offline playback

**Features to port**
- Download authorization and quota checks.
- Download queue, progress, pause/cancel, retry and resume.
- Signed URL refresh for the same authorized request.
- Local file validation and server completion finalization.
- Downloads guide and friendly error messages.

**Tasks**
1. Select and test a Flutter/native download implementation that supports the required Android background behaviour.
2. Reproduce the existing request lifecycle: request → authorization → transfer → retry/resume → local validation → server finalization.
3. Preserve cancellation race protection; a late authorization response must not start a cancelled download.
4. Preserve request IDs and same-request URL refresh rules to avoid duplicate quota consumption.
5. Store media only in app-controlled storage; do not expose storage credentials or make private media public.
6. Verify file size/integrity and server-side completion before marking the operation fully complete.
7. Handle app termination and force-stop honestly: preserve partial files and allow resume where supported; do not promise guaranteed transfer after force-stop.
8. Decide whether old React Native downloaded files can be imported. If not, disclose that users may need to download again after upgrade.
9. Test low storage, permission denial, Wi-Fi/mobile changes, signed URL expiry, repeated retries, interrupted transfer, cancellation and device reboot.

**Exit gate**
- Paid/Premium download rules match the existing server contract.
- Cancelled downloads cannot restart unexpectedly.
- Partial downloads resume safely and completed files are verified.
- Server completion is idempotent and does not double-consume access.

### Phase 12 — Admin, media CMS and operations

**Features to retain or port**
- Admin dashboard and protected entry.
- Movie and artwork upload.
- Multipart R2 video upload and upload recovery.
- Attach assets to movies/episodes and publish controls.
- Series, season and episode management.
- Admin member/payment insights, announcements and moderation reports.

**Tasks**
1. Confirm whether Flutter admin screens are needed on mobile; preserve full backend/admin capability regardless.
2. Enforce admin role in Edge Functions/database, never based only on a hidden Flutter route.
3. Port the existing upload session stages: create → sign parts → upload → retry → complete → server verifies object/size → ready → attach/publish.
4. Keep read/write R2 tokens server-side and separate with least privilege.
5. Show progress by stage and allow recovery/abort only through authorized server operations.
6. Keep publish guards: assets must be server-reported ready and content rights must be approved.
7. Port series integrity and admin operation error states.
8. Add audit records/trace identifiers for high-impact admin actions.

**Exit gate**
- Non-admin users receive server-side denial for every admin operation.
- Admin can upload a staging asset, recover an interrupted upload, attach it and publish valid content.
- Incomplete/unlicensed assets cannot be published.

### Phase 13 — App settings, diagnostics and accessibility

**Tasks**
1. Port account/profile settings, playback settings, subtitle styles, downloads preferences and notification settings that exist in the source.
2. Port diagnostics and app feedback without exposing tokens, private URLs or secrets.
3. Add accessible labels, touch targets, text scaling, contrast and screen-reader support.
4. Verify low-end Android performance, memory use, image caching and list scrolling.
5. Add crash reporting and operational analytics with appropriate privacy controls.
6. Verify app update, sign-out and account deletion behaviour.

**Exit gate**
- Settings survive relaunch and apply correctly.
- Diagnostics can help identify failures without disclosing sensitive values.
- Accessibility and performance smoke tests pass.

### Phase 14 — Full regression, security and release candidate

**Required test groups**

| Test group | Minimum acceptance |
|---|---|
| Build and analysis | Release build, `flutter analyze`, unit/widget tests all pass |
| Authentication | Signup email code, login, new-device email code, recovery, trusted-device, profile, logout, account security |
| Catalogue | Search, category changes, pagination, refresh, empty/error states |
| Streaming | Free/Premium/preview authorization, signed URL refresh, player lifecycle |
| Ads | Pre-roll, mid-roll, Premium ad-free, no-fill, error, background/foreground |
| Payments | Success, failure, cancel, pending, replay, mismatch, duplicate webhook |
| Downloads | Authorization, quota, resume, retry, cancel, finalization, low storage |
| R2/CMS | Private object access, upload, recovery, publish guards, role denial |
| User data | Migration, account separation, local storage repair, history/favourites |
| Device QA | Small/large screen, low memory, weak network, supported Android versions |

**Security checklist**
- No service-role key, Flutterwave secret, webhook hash or R2 secret in the app bundle.
- RLS and server-side role checks remain in force.
- Stream/download entitlements are verified server-side.
- Signed URLs expire and are not logged.
- Payment redirects do not grant entitlement.
- Admin uploads and publishing remain server-authorized.
- Rights register blocks unlicensed ad-supported content.
- Deep links validate references and never trust client-supplied payment status.

**Exit gate**
- All P0/P1 defects are closed.
- No critical or high security issue remains unresolved.
- Test evidence and device/build versions are recorded.
- Product owner approves the release candidate.

### Phase 15 — Staged migration and production release

**Tasks**
1. Create a signed Android release candidate using the production application ID and original signing credentials.
2. Confirm the Flutter build upgrades the existing app correctly; test install-over-existing-app behaviour with real upgrade data.
3. Do not change the production application ID, bundle ID, URL scheme or signing identity without a separately approved migration plan.
4. Publish to internal testing first, then closed testing, then a controlled production rollout.
5. Monitor crashes, login, catalogue, playback, ad fill/errors, payment verification, download failures and API error rates.
6. Keep the previous React Native release and rollback instructions available.
7. Make only backward-compatible backend changes during the rollout; avoid destructive schema or function changes.
8. Increase rollout gradually only when the agreed stability metrics pass.
9. Prepare iOS signing, entitlements, deep links, IMA and device QA as a separate release gate after Android.

**Exit gate**
- Upgrade from the existing production application succeeds on test accounts/devices.
- Staged release meets the agreed stability thresholds.
- Rollback route is tested and documented.
- iOS is not declared ready until its own complete device/release matrix passes.

---

## 4. Critical access and monetization rules

These are product contracts and must remain explicit in code, tests and admin publishing:

| Content class | Streaming | Ads | Download |
|---|---|---|---|
| Free with Ads | Server-authorized for an eligible user | Pre-roll; configurable mid-roll | Only if a separate download policy explicitly allows it |
| PAXI Premium | Requires active Premium entitlement | No ads | Follow existing Premium download rules |
| Single-film paid download | Does not automatically grant streaming | No ad-free stream entitlement | Existing one-title/one-completed-download contract |
| Trailer/preview | Separate preview authorization | Separate policy; no assumption | Not automatically downloadable |

The client can display a decision, but `authorize-stream`, `authorize-download` and trusted server entitlement logic remain the final authority.

## 5. Definition of done for every ticket

Every development task must include:

1. **Requirement:** exact user-visible or backend behaviour expected.
2. **Source reference:** existing screen, service, state machine, SQL migration or Edge Function being ported.
3. **Dependencies:** what must already be complete.
4. **Implementation:** files added/changed and API contract used.
5. **Tests:** unit, widget, integration and physical-device tests as applicable.
6. **Security check:** identify any access, payment, storage or personal-data implications.
7. **Acceptance result:** pass/fail evidence, not a verbal claim.
8. **Documentation:** update feature matrix, decisions and release notes.

A ticket cannot be marked complete because it compiles only. A phase cannot be marked complete while a required acceptance item is skipped.

## 6. Project tracking and anti-drift process

Maintain these documents in the Flutter repository:

- `docs/PAXI_FLUTTER_MASTER_PLAN.md` — this plan; update only through recorded decisions.
- `docs/FEATURE_PARITY_MATRIX.md` — one row per existing screen/service/workflow.
- `docs/BACKEND_CONTRACTS.md` — Edge Function inputs/outputs, auth requirements and error codes.
- `docs/DECISIONS.md` — approved architecture/product changes with reasons.
- `docs/RISK_REGISTER.md` — owner, severity, mitigation and status for every material risk.
- `docs/TEST_MATRIX.md` — automated, staging and device tests with evidence.
- `docs/RELEASE_RUNBOOK.md` — build, signing, store rollout and rollback.
- `CHANGELOG.md` — user-visible and technical changes per milestone.

Use only these task states:

- `NOT STARTED`
- `IN PROGRESS`
- `BLOCKED` (must include blocker and next action)
- `IN REVIEW`
- `VERIFIED COMPLETE`

At the end of every work session, record: current phase, completed tasks, files changed, commands/tests run and results, remaining tasks, blockers and the exact next task. The next session starts by reading this record and continuing the same phase. Do not reopen completed phases unless a regression or an approved change requires it.

## 7. Initial milestone order

The first implementation sequence is fixed:

1. Phase 0 scope and parity inventory.
2. Phase 1 source/backend audit and repository setup.
3. Phase 2 blank Flutter app, Android build and CI.
4. Phase 3 shared architecture, design system and routing.
5. Phase 4 authentication.
6. Phase 5 catalogue and movie details.
7. Phase 6 rights/access rules.
8. Phase 7 payments and entitlements.
9. Phase 8 secure player.
10. Phase 9 ads.
11. Phase 10 library and local data.
12. Phase 11 downloads.
13. Phase 12 admin/CMS.
14. Phase 13 settings and diagnostics.
15. Phase 14 regression/security/release candidate.
16. Phase 15 staged Android launch, then iOS.

**Immediate next task:** start Phase 0 by building the feature parity matrix from the uploaded source. Do not begin implementing the Flutter player or advertising before the foundation, contracts, access rules and catalogue are mapped.

---

## 8. Current source references and technical checks

- Official Flutter release notes: https://docs.flutter.dev/release/release-notes
- Supabase Flutter package: https://pub.dev/packages/supabase_flutter
- Supabase Flutter installation: https://supabase.com/docs/reference/dart/installing
- Riverpod package: https://pub.dev/packages/flutter_riverpod
- GoRouter package: https://pub.dev/packages/go_router
- Flutter video player package: https://pub.dev/packages/video_player
- Flutter Google IMA package: https://pub.dev/packages/interactive_media_ads
- Flutterwave hosted checkout: https://developer.flutterwave.com/docs/collections-inflow/flutterwave-standard
- TMDB API commercial-use FAQ: https://developer.themoviedb.org/docs/faq

**Important:** Package versions, store policies, SDK minimums and provider terms must be rechecked at implementation and release time. The versions recorded in this plan are a starting baseline from the plan date, not a promise that no later compatible release or policy change exists.

---

## Current execution status — 11 December 2026

### Phase 0 — Feature inventory

**Status: VERIFIED COMPLETE (source inventory prepared).** The detailed feature parity matrix is in `PAXI_PHASE_0_FEATURE_INVENTORY.md`. It covers current tabs, drawer and stack routes, domain services, state machines, local persistence keys, device file paths, the unrouted `NetworkStreamScreen`, and explicit platform scope decisions.

### Phase 1 — Connected backend audit

**Status: PARTIALLY VERIFIED; provider configuration gates remain open.** Read-only inspection was performed against the connected Supabase project selected by the source archive's `.env.example` (`xdsnggarnjxqesascjhf`).

Verified on 11 December 2026:
- Project status `ACTIVE_HEALTHY`.
- 29/29 migration version/name pairs in the live ledger match the 29 source migration files.
- 18/18 source Edge Function slugs are present and `ACTIVE`.
- 32 public tables; all 32 have RLS enabled.
- Supabase Storage bucket `paxi-media` is present and private.
- Live rows include 2 movies, 1 series, 1 episode, 13 media asset records, 2 profiles, no payment transactions, and no movie/pass entitlements.
- The detailed findings, function versions, storage counts, RLS warnings and secret-verification limits are in `PAXI_BACKEND_IMPORT_AUDIT.md`.

Important safety decisions:
- No production migrations or Edge Functions were re-applied. The live backend is already imported.
- Two `archive_unapplied` migrations remain unapplied intentionally; do not run them without a separate review.
- Three Phase 2C SQL migration files are reconstructed and not proven byte-for-byte canonical.
- Four deployed function entrypoints match the ZIP text after whitespace normalization; 14 differ. The live deployed source is authoritative; do not bulk-deploy the ZIP.
- R2 external objects and provider secret presence could not be verified through the connected Supabase tools. Verify them separately without disclosing secret values.
- Supabase reports zero critical findings, plus warnings for leaked-password protection, two authenticated-callable `SECURITY DEFINER` functions, and RLS policy performance/duplication.

### Environment limitation

The current execution environment does not have the Flutter or Dart SDK installed. Flutter project generation, `flutter pub get`, `flutter analyze`, tests, and Android builds must be run in an environment with the approved Flutter SDK. Do not describe a build as successful until those commands have actually passed.

### Outstanding Phase 1 external checks

The following backend handoff checks remain open and must be closed before production release:
1. Pull the canonical remote schema/migration history and replace/annotate the three reconstructed historical SQL files in a separate source branch; do not reset or replay production.
2. Review the 14 deployed Edge Function entrypoints that differ from the ZIP and record their current contracts/source as the canonical baseline. Do not redeploy the ZIP copies.
3. Verify the presence (not the values) of the documented Flutterwave and R2 Edge Function secrets in the Supabase Dashboard, and inspect the matching R2 bucket, object inventory, lifecycle and CORS directly in Cloudflare.
4. Run safe staging contract checks for auth, stream authorization, download authorization/finalization, admin upload restrictions, Flutterwave verification/webhook handling and RLS.

Keep these items recorded as external release gates. The Flutter work is maintained in the separate `paxi_flutter/` workspace. Keep the React Native source unchanged, use only the existing Supabase project URL and publishable client key in the Flutter app, keep all server-side credentials out of the client, and use a staging environment for any test that writes data or triggers payment/storage workflows.


## Execution update — 11 December 2026 (Flutter workspace scaffold)

A separate `paxi_flutter/` workspace has been created. It contains the Flutter app bootstrap, PAXI theme, Riverpod/GoRouter navigation shell, Supabase Flutter initialization using only the existing project's publishable key, a read-only published movie catalogue repository/DTO, initial catalogue unit test source, and a platform-shell bootstrap script. The original Expo/React Native project remains unchanged.

**Status: scaffold prepared, not a verified build.** `pubspec.yaml` and analysis YAML parse successfully; JSON environment files parse; the bootstrap shell script passes `bash -n`; no privileged secrets appear in Dart source. The environment has no Flutter/Dart SDK and its network cannot resolve the Supabase hostname, so `flutter pub get`, `flutter analyze`, `flutter test`, platform generation and a live client query have not been run.

The Phase 1 provider gates remain open: external R2 inventory/CORS and Edge Function secret-presence checks require Cloudflare/Supabase Dashboard access not exposed by the connected tools. The deployed source of 14 Edge Function entrypoints differs from the ZIP and remains authoritative. No production Supabase data or configuration was changed. See `PAXI_WORK_START_REPORT.md` and `paxi_flutter/docs/phase2-foundation-status.md`.


### Phase 5 execution update — 11 December 2026

**Status: PARTIALLY IMPLEMENTED; external key and runtime acceptance remain open.** A metadata-provider boundary and Trakt read-only provider are implemented for trending movies, trending TV shows and title search. Home and Explore use familiar streaming catalogue labels. Trakt artwork is cached to local app storage as required by its image policy. Trakt metadata is kept separate from PAXI's own playable-media catalogue; it does not grant stream or download access.

The API app must be registered by the PAXI owner. Trakt currently requires a developer app registration with an app link, a public privacy policy link and a visible non-endorsement notice. A verified GitHub account is required for developer registration. The actual Client ID has not been issued or added to the local development config in this workspace, so no authenticated/live Trakt HTTP response has been verified. The Client ID field and API request code are ready.

Remaining Phase 5 gates include the real Trakt Client ID, Flutter SDK analyzer/tests, live API smoke tests, catalogue search/category pagination, PAXI-owned series/seasons/episodes, Continue Watching integration and artwork-signing checks for private PAXI media. Do not mark Phase 5 complete until those are passed.
