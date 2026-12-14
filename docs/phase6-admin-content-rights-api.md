# PAXI Phase 6 — Admin content-rights API

## Function

`manage-content-rights` is an authenticated, admin-only Edge Function. It uses Supabase Auth `getUser(accessToken)` to verify the caller, then checks the server-side `profiles.role = 'admin'` record. It does not trust client metadata or a role passed in the request body.

All calls are POST requests with a JSON body and a valid signed-in user session.

## Actions

### `list`

Request:
```json
{ "action": "list", "limit": 50 }
```

Returns rights records, associated permission rows, territory rows and a resolved catalogue title.

### `catalogue`

Request:
```json
{ "action": "catalogue", "contentType": "movie", "search": "title", "limit": 50 }
```

Supported content types: `movie`, `series`, `episode`.

### `save_draft`

Creates a new draft or updates an existing draft. Drafts only; submitted or approved records cannot be edited through this action.

Request fields:
- `contentType`, `contentId`
- `rightsHolder`, optional `licensorName`, `licenceReference`
- `licenceStartsAt`, optional `licenceExpiresAt`
- `territoryMode`: `worldwide`, `allowlist`, or `blocklist`
- `countryCodes`: ISO 3166-1 alpha-2 codes
- `permissions`: explicit `streaming`, `download`, `preview`, and `advertising` grant booleans plus optional conditions

The function validates the selected title against the PAXI catalogue and writes the parent record and child rows. Any partial child-write failure leaves the parent in draft status.

### `submit_for_review`

Request:
```json
{ "action": "submit_for_review", "id": "rights-record-uuid" }
```

Only a draft can be submitted.

### `review`

Request:
```json
{ "action": "review", "id": "rights-record-uuid", "decision": "approve", "note": "Reviewed against signed agreement." }
```

Decisions: `approve`, `suspend`, `revoke`.

Approval requires a pending-review record, an active date window, all four permission rows, no unresolved conditions on granted permissions, a valid allowlist when selected, and no overlapping approved licence for the same title. The server records the approving admin profile and timestamp.

## Product rules

- Worldwide licences do not require viewer-country lookup.
- Country restrictions are recorded only when the signed licence requires them.
- Viewer nationality is never a permission field.
- Monetization and subscription access remain separate from distribution rights.
- AI may assist with extracting or flagging licence details later, but cannot approve a licence.

## Current implementation boundary

This API supports catalogue selection, draft registration, submission, approval, suspension and revocation. Supporting-document upload and the Flutter admin interface are the next implementation slices. The existing database has a private `paxi-media` bucket and an asset-kind enum that does not yet include licence documents; do not misuse the subtitle/movie media types for contracts. Add a dedicated private document path and typed asset handling before enabling document uploads.

## Deployment

Feature branch only. Do not deploy this function until the admin UI, supporting-document path, automated checks and staging admin/non-admin authorization tests have passed.
