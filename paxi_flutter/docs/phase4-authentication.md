# PAXI Flutter — Phase 4 authentication and account security

Status: implementation authored. Flutter SDK analyzer, widget/unit test execution, live email delivery and physical-device acceptance are pending because this workspace does not have Flutter/Dart installed and this environment cannot run the app on a device.

## Agreed email-code behaviour

The registration and password-recovery screens call Supabase Auth. Supabase Auth sends the email messages through the project's existing Auth SMTP configuration. The app asks the user to type the code from the email; there is no email magic-link-only registration flow. User-facing copy says **email verification code**, **password recovery code** or **new-device verification code**. The deployed device-login endpoint still returns the historical JSON field `requiresOtp`; Flutter reads that field only as a backend compatibility detail and never displays the term to users.

The code is not hard-coded to six digits for signup or recovery. The app accepts 6–10 numeric digits because Supabase's project configuration determines the code length. The separate new-device flow uses the existing PAXI Edge Function and expects exactly six digits.

## Implemented Flutter flow

1. **Create account** — validates display name, email and password; calls Supabase `signUp`; requires Confirm email to be enabled; waits for the code.
2. **Verify email** — validates the code and calls Supabase `verifyOTP` with the signup type. A session must be returned before the account enters the app.
3. **Sign in** — asks the existing `begin-device-login` Edge Function to check credentials and installation trust. A trusted installation signs in with email/password; a new installation receives a separate six-digit email challenge. A missing or malformed device-check response is rejected rather than treated as a trusted installation.
4. **Verify new device** — submits the challenge ID, code and persistent installation ID to `verify-device-login`; then completes Supabase password sign-in. The live database RPC already consumes the code and atomically trusts the installation, so the client does not duplicate that server operation.
5. **Resend** — supports signup email-code resend, new-device code resend and password-recovery code resend.
6. **Password recovery** — calls `resetPasswordForEmail`, verifies the recovery code, updates the password and returns to sign-in.
7. **Account security** — signed-in users can change their password after supplying the current password, sign out of the current device, or request account deletion through the existing `delete-account` Edge Function.
8. **Profile** — uses the existing `ensure_my_profile` RPC and allows display-name and phone-field updates. The phone value is explicitly not marked as verified. The client cannot update `role` or `phone_verified`.
9. **Session persistence** — Supabase session and a stable per-installation identifier are stored with `flutter_secure_storage`. The platform bootstrap script sets Android minSdk to 24 and disables Android backup so encrypted secure-storage data is not restored without its Keystore key. Auth-state changes switch between the auth screen and the signed-in navigation shell.

## Existing backend contracts preserved

- Supabase Auth remains the identity provider; no parallel user/password store was added.
- `ensure_my_profile` creates/repairs the user's profile without accepting a role argument.
- `profiles` allows the signed-in user to update `display_name`, `avatar_url` and `phone`; role and phone verification remain server-managed. This Phase 4 client updates only display name and phone.
- `begin-device-login`, `verify-device-login` and `trust-current-device` remain deployed and unchanged.
- The live `consume_paxi_device_login_challenge` SQL function atomically consumes a valid challenge and inserts/updates the matching row in `paxi_trusted_devices`. This live behaviour was inspected directly; no migration or redeploy was required.
- Account deletion is delegated to the existing `delete-account` Edge Function.
- No service-role key, SMTP password, device-code pepper, payment secret or R2 secret is included in Flutter.

## SMTP distinction to keep in mind

Supabase Auth SMTP is the sender for signup confirmation and password-recovery messages. The deployed `begin-device-login` function is separate: its source reads its own Edge Function secrets (`SMTP_HOSTNAME`, `SMTP_PORT`, `SMTP_SECURE`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `SMTP_FROM`, and `DEVICE_OTP_PEPPER`). Supabase Auth SMTP settings are not automatically exposed as Edge Function environment variables. The secret values are not readable through the connected project tools, so their presence and correctness have not been independently verified here. No SMTP setting or secret was changed.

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

## Verification gate

Run on the Flutter 3.50 / Dart 3.14 workspace:

```sh
flutter pub get
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
```

Then use a real test inbox and Android device to verify: signup email received, correct and incorrect signup codes, resend signup code, confirmed sign-in, incorrect password, new-device security code, trusted-device sign-in without another code, device reinstall/new installation, password recovery and resend, password change with current password, profile update, local sign-out/session restore after app restart, and account deletion with a disposable test user.

Do not mark Phase 4 fully verified until all automated checks and the real email/device acceptance tests pass.
