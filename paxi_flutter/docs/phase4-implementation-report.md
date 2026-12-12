# PAXI Movie — Phase 4 Authentication Implementation Report

**Status:** Flutter implementation authored; automated SDK and live-device verification remain outstanding.

## Scope implemented

- Email/password account registration with Supabase Auth.
- Signup email verification code entry, resend, and verification using the existing Supabase Auth email sender.
- Password sign-in, including the existing trusted-installation check.
- Six-digit new-device verification code flow through the deployed PAXI Edge Functions.
- Password recovery email code, recovery verification, and password replacement.
- Auth session persistence through `flutter_secure_storage`; the native bootstrap script sets Android minSdk 24 and disables Android backup for secure-storage safety.
- Persistent per-installation identity stored in secure storage for the existing device-trust contract.
- Profile initialization through `ensure_my_profile`; editable display name and phone field.
- Password change with current-password confirmation.
- Local-device sign-out and permanent account deletion through the existing server endpoint.
- Auth-state-driven transition between the authentication screen and signed-in navigation shell.

## Email wording and SMTP integration

The Flutter UI consistently uses these labels: **Email verification code**, **Password recovery code**, and **New-device verification code**. It does not present email verification as a magic-link-only flow.

Signup and password-recovery messages use Supabase Auth's existing email/SMTP configuration. The app verifies the numeric code using the corresponding Supabase Auth verification type. The Auth email templates must render Supabase's `{{ .Token }}` value as the code; no SMTP credentials or settings were changed by this implementation.

The deployed `begin-device-login` Edge Function sends a separate new-device code and reads its own Edge Function secrets (`SMTP_HOSTNAME`, `SMTP_PORT`, `SMTP_SECURE`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `SMTP_FROM`, and `DEVICE_OTP_PEPPER`). These are independent from Supabase Auth SMTP settings. Secret values are not exposed by the project inspection tools, so their presence and mail delivery were not tested. The Flutter client does not contain any of these secrets.

The existing deployed Edge Function JSON response includes a historical property named `requiresOtp`. That property is retained strictly as an internal backend compatibility detail. Flutter validates it as a boolean and fails closed on malformed responses; users see code terminology only.

## Existing backend reused

The connected Supabase project was healthy during inspection. The existing `begin-device-login`, `verify-device-login`, `trust-current-device`, and `delete-account` functions were active. The live `consume_paxi_device_login_challenge` SQL function already consumes a valid code and inserts/updates the trusted installation in the same database transaction. The Flutter work therefore reuses the current function and RPC contracts without a migration or function redeployment.

The `profiles` table is used as it exists. The client only edits `display_name` and `phone`; `role` and `phone_verified` remain server-controlled. A phone number saved in the profile is not represented as verified.

## Files added or updated

- `lib/core/storage/paxi_secure_storage.dart`
- `lib/app/app_providers.dart`
- `lib/main.dart`
- `lib/core/routing/app_router.dart`
- `lib/features/auth/data/auth_repository.dart`
- `lib/features/auth/domain/auth_validation.dart`
- `lib/features/auth/domain/paxi_profile.dart`
- `lib/features/auth/presentation/auth_page.dart`
- `lib/features/profile/profile_page.dart`
- `test/features/auth_validation_test.dart`
- `docs/phase4-authentication.md`
- `README.md` and phase-tracker documentation

## Checks performed here

- `pubspec.yaml` parsed successfully.
- Relative Dart imports resolved to files in the workspace.
- Delimiter/string structural scan passed for all Dart sources.
- No user-visible `OTP` wording remains on the authentication or profile screens.
- No service-role, SMTP-password, or device-pepper secret assignment was found in shipped Dart/config/docs source.
- The local ignored `env/development.json` file is excluded from the ZIP archive.
- The native bootstrap script includes Android secure-storage compatibility defaults for new platform shells.

## Verification still required

The current execution environment does not have Flutter or Dart installed. As a result, `flutter pub get`, `dart format`, `flutter analyze`, `flutter test`, Android/iOS builds, and real inbox/device acceptance tests could not be run here. The source-level checks above are not substitutes for those commands.

Run these on the Flutter 3.50 / Dart 3.14 development machine:

```bash
flutter pub get
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
```

Then test on a physical Android device with a disposable account and inbox: signup code delivery and verification, invalid and resent codes, trusted-device first and repeat sign-in, another/new installation, password recovery and resend, password change, profile save, session restore after app restart, local sign-out, and account deletion.

**Release gate:** do not call Phase 4 production-verified until the SDK checks and live email/device acceptance pass. No live Supabase database, Edge Function, SMTP secret, or user account was modified during this work.
