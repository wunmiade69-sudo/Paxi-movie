# PAXI Movie — Connected Supabase Import Audit

**Audit date:** 11 December 2026  
**Source archive:** `paxi-movie-state-machine-upgrade-2026-11-09-1.zip`  
**Connected project ref:** `xdsnggarnjxqesascjhf`  
**Project API URL:** `https://xdsnggarnjxqesascjhf.supabase.co`  
**Audit type:** Read-only inspection. No production migrations, function deployments, storage writes, or secret changes were made.

## Executive result

The PAXI backend described by the supplied source archive is already present in the connected Supabase project. A duplicate import is not required and would be unsafe without source reconciliation.

| Component | Source archive | Live Supabase | Audit result |
|---|---:|---:|---|
| Database migrations | 29 SQL migration files | 29 recorded versions | **29/29 version names present** |
| Unapplied archived migrations | 2 files in `archive_unapplied/` | Not recorded as applied | **Correctly excluded; do not import blindly** |
| Edge Functions | 18 deployable function folders | 18 functions | **18/18 ACTIVE** |
| Public database tables | Source migrations define PAXI schema | 32 public tables | **Present; RLS enabled on all 32** |
| Private Supabase Storage bucket | `paxi-media` referenced by code | Present, private, 2 objects | **Present** |
| External Cloudflare R2 | Referenced by server-side functions | Not inspectable through Supabase Storage listing | **External object inventory not verified** |
| Provider secrets | Names documented, values intentionally absent | Secret inventory not available through connected tools | **Presence not verified** |

## Connected project

- Project ref: `xdsnggarnjxqesascjhf`
- Status: `ACTIVE_HEALTHY`
- Region: `eu-central-1`
- PostgreSQL engine: 17
- The project ref matches the `EXPO_PUBLIC_SUPABASE_URL` in the uploaded source archive's `.env.example`.

A second Supabase project was visible in the account, but it does not match the URL configured by the uploaded PAXI source and was not changed.

## Database migration reconciliation

The live migration ledger contains the same 29 version/name pairs as `supabase/migrations/` in the archive. There is no missing version in the live ledger relative to that directory.

Important caveats:

1. Three historical Phase 2C migration files (`20260817161447`, `20260817161558`, `20260817162956`) are identified in the supplied deployment notes as reconstructed representations of live schema state. Their names/versions match the live migration ledger, but the archive does not prove the SQL bodies are byte-for-byte the original historical files.
2. Two SQL files under `supabase/archive_unapplied/` are intentionally excluded from the live ledger. They describe an interim VIP/permanent-purchase model and a separate download retry/concurrency change. They must not be imported automatically; first reconcile them against the current Premium/one-download entitlement model and live RPC definitions.
3. Do not run `supabase db reset`, bulk `db push`, or a wholesale migration replay against the connected production project.
4. For a reproducible clean environment, first obtain the canonical remote schema/history (`supabase db pull`) and reconcile the reconstructed historical files before using this archive to bootstrap a different project.

## Edge Function reconciliation

All 18 function slugs from the archive exist in the live project and report `ACTIVE`.

| Function | Live version | JWT verification |
|---|---:|---|
| `admin-media-upload` | 15 | On |
| `authorize-artwork` | 2 | On |
| `authorize-download` | 18 | On |
| `authorize-preview` | 20 | On |
| `authorize-stream` | 14 | On |
| `begin-device-login` | 6 | Off (function performs its own challenge/auth validation) |
| `complete-download` | 14 | On |
| `delete-account` | 14 | On |
| `flutterwave-initialize` | 14 | On |
| `flutterwave-return` | 14 | Off (public return redirect) |
| `flutterwave-verify` | 14 | On |
| `flutterwave-webhook` | 14 | Off (webhook authenticates with provider hash) |
| `pass-quote` | 16 | On |
| `paystack-initialize` | 17 | On (retired compatibility stub) |
| `paystack-verify` | 17 | On (retired compatibility stub) |
| `paystack-webhook` | 17 | Off (legacy acknowledgement only; does not grant access) |
| `trust-current-device` | 6 | On |
| `verify-device-login` | 6 | Off (function validates the challenge) |

A whitespace-normalized source comparison of deployed entrypoints against the local ZIP found matching text for only four functions (`delete-account`, `flutterwave-return`, `pass-quote`, `verify-device-login`); the other 14 entrypoints differ. The live deployment versions for several high-risk functions are materially newer than the versions described in earlier archive notes (notably download authorization v18, preview authorization v20, admin media upload v15, and stream authorization v14).

**Decision:** keep the live deployed functions authoritative. Do not deploy the local ZIP's function copies as a batch. For future modifications, retrieve the deployed function source, reconcile it with the repository, review the diff, and deploy only the individually approved function with its current JWT setting.

## Live schema and data snapshot

- Public base tables: **32**.
- RLS enabled: **32/32**.
- RLS disabled: **0**.
- Actual SQL count snapshot: 2 movies, 1 series, 1 episode, 13 media asset records, 2 profiles, 0 payment transactions, 0 single-film entitlements, 0 Premium pass entitlements, 0 categories, 0 genres.

Current catalogue snapshot:

| Content | Status | Published | Stream/download asset linked |
|---|---|---:|---:|
| `The Legend of Aang: The Last Airbender` | published | Yes | Yes |
| `Green Lantern S1EP1` (movie row) | draft | No | No |
| `Green Lantern S1EP1` (series row) | draft | No | — |

Media asset metadata counts by provider/status:

- R2: 1 pending movie, 1 pending episode, 1 ready movie, 1 ready episode, 3 failed movies, 1 failed episode.
- Supabase Storage: 3 pending movies, 1 ready poster and 1 ready trailer.

The content database currently has no payment or Premium entitlement rows. This does not prove that live payment configuration is missing; it means payment test transactions and entitlement fulfillment still need a controlled staging test.

## Storage snapshot

| Supabase bucket | Public | Current object count | Handling |
|---|---:|---:|---|
| `paxi-media` | No | 2 | Existing private media bucket; preserve and keep private |
| `Pax music` | Yes | 12 | Existing public music bucket; unrelated to protected movie masters; do not repurpose |

Cloudflare R2 is an external provider, not a Supabase Storage bucket. The 13 `media_assets` records describe objects with R2/Supabase provider metadata, but this audit cannot validate that every R2 object exists or that its byte size/checksum matches the database record.

## Security and health findings

- Supabase critical-severity issues: **0**.
- Health warnings at warning severity: **0**.
- Security warnings:
  - Leaked password protection is disabled in Supabase Auth.
  - `public.ensure_my_profile()` and `public.has_movie_entitlement(uuid)` are `SECURITY DEFINER` and callable by authenticated users. Both definitions inspected in this audit check `auth.uid()` and restrict their operations to the signed-in user, but they still require an explicit security-owner review and least-privilege decision.
- Performance warnings:
  - 11 RLS policy locations may re-evaluate auth calls per row; Supabase recommends wrapping stable auth function calls in a scalar subquery where appropriate.
  - The linter reports multiple permissive policies across catalogue/admin tables (55 affected role/action combinations). These are performance/maintainability warnings, not proof of an access-control bypass.
- Informational findings include several RLS-enabled service-only tables without direct client policies. Do not add broad client policies merely to silence those notices.

No security policy, function grant, or Auth setting was changed during this audit.

## Secrets and external integrations

The source documentation lists the following server-side settings:

- Flutterwave: `FLUTTERWAVE_SECRET_KEY`, `FLUTTERWAVE_WEBHOOK_HASH`; optional `FLUTTERWAVE_REDIRECT_URL`.
- R2: `R2_ACCOUNT_ID`, `R2_BUCKET`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_UPLOAD_ACCESS_KEY_ID`, `R2_UPLOAD_SECRET_ACCESS_KEY`; optional `R2_MAX_UPLOAD_BYTES`.

The connected Supabase toolset used for this audit does not expose a safe secret-presence listing. Secret values were not requested, read, exported or changed. Verify presence through Supabase Dashboard → Edge Functions → Secrets without copying secret values into chat or the Flutter project. Also verify the R2 bucket, object lifecycle and CORS settings directly in Cloudflare.

## What is and is not imported

**Already present in Supabase:** the database schema/migration history, 32 RLS-enabled tables, 18 active Edge Functions, the private `paxi-media` bucket, and existing rows/metadata listed above.

**Not stored in Supabase and therefore not “imported” there:** the Flutter mobile application source, images/assets in the local ZIP, local device preferences, downloaded offline video files, Android/iOS signing credentials and the web frontend. These belong in the Flutter source repository, device migration process, app-store/build systems or their respective external storage providers.

The uploaded ZIP contains application source and backend source files, but does not contain the full-length licensed movie masters. Do not assume that metadata rows mean the underlying R2 objects are present or licensed for streaming/advertising.

## Required actions before a production data migration or release

1. Keep production Supabase unchanged while the Flutter client is built against this existing schema.
2. Obtain canonical remote migration/schema history before any clean bootstrap or a future separate staging project.
3. Reconcile the 14 differing Edge Function entrypoints; use deployed live source as the starting point.
4. Verify server secret presence (without disclosing values) and validate R2 object keys, sizes and signed-URL behaviour.
5. Review the security warnings, especially the two callable `SECURITY DEFINER` functions and leaked-password protection setting.
6. Run Flutterwave test transactions and webhook replay/invalid-signature tests in a dedicated test/staging path.
7. Test cross-user RLS, admin upload restrictions and streaming/download authorization before release.
8. Build a legacy local-data migration bridge for the existing AsyncStorage/SecureStore keys and download directory; test in-place upgrade with the original app ID/signing key before assuming old data remains accessible.

## Audit conclusion

**Backend import status: present and active for the audited project.** No duplicate migrations or Edge Functions were imported because the live project already contains them and the ZIP includes function-source drift. **External R2 objects and provider secrets remain unverified.** The next safe work is the Flutter client foundation and contract-parity implementation, not a backend reset or bulk redeployment.


## Additional verification — Flutter client access (11 December 2026)

A read-only policy inspection confirmed `public.catalogue_public_read_movies` grants catalogue SELECT only for rows where `status='published'` and `is_published=true`. The Flutter foundation uses the matching predicates. Private `media_assets` are admin-readable only; the mobile client does not query private storage keys or sign private media URLs directly. Private artwork and stream access remain routed through the existing server Edge Functions in later phases.

The first Flutter workspace is separate at `/mnt/data/paxi_flutter/`. No Supabase migration, Edge Function deployment, user data change, storage write or secret update was made. Direct Cloudflare R2 inspection and Edge Function secret-presence verification remain external blockers.
