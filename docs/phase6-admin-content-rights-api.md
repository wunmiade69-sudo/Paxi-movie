# PAXI Phase 6 — Admin content-rights API and AI review

## Admin identity and access control

Content-rights operations are available only to authenticated users whose server-side `profiles.role` is `admin`. The Edge Functions validate the bearer token with Supabase Auth `getUser(accessToken)`; they never trust a role or email supplied in the request body.

The current PAXI admin account `wunmiade69@gmail.com` was verified in the project's `profiles` table as an admin. No second admin account is required. The database role remains the access-control source of truth.

## Function: `manage-content-rights`

All calls are POST requests with a JSON body and a valid signed-in user session.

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

## Function: `ai-review-content-rights`

This is the PAXI licence review assistant. It is invoked explicitly by an administrator from the existing admin workflow; it does not run automatically on page load or when a draft is saved.

### Request

POST to `/functions/v1/ai-review-content-rights` with the signed-in admin access token and this JSON body:

```json
{
  "rightsRecordId": "rights-record-uuid",
  "document": {
    "filename": "distribution-licence.pdf",
    "mimeType": "application/pdf",
    "base64": "BASE64_FILE_BYTES"
  }
}
```

Accepted documents: PDF, DOCX, DOC and UTF-8 TXT. Maximum file size is 8 MB. The function validates the MIME type, extension and file signature before sending the document for analysis. The document is sent as a file input to the Google Gemini Interactions API; PDF inputs use high visual detail so the model can inspect page images and small print.

### What the AI checks

The assistant compares the licence against the rights record loaded directly from Supabase. It extracts the parties, document reference, title or catalogue scope, territory wording, term dates, exclusivity and sublicensing terms, signature status, and whether streaming, downloads, previews and advertising are explicitly granted.

It flags missing or ambiguous clauses, title/party mismatches, date or territory conflicts, restricted platforms/channels, unresolved conditions, signature gaps, and other issues requiring human attention. Each finding includes severity, explanation, an evidence excerpt when available, page reference when identifiable, and a recommended next action.

### Response

The response contains:
- `auditId` and `rightsRecordId`
- `report.summary`
- `report.recommendation`: `ready_for_human_review`, `needs_more_information`, `high_risk_manual_review`, or `insufficient_evidence`
- `report.confidence`, extracted fields, permission assessment, findings and open questions
- `humanApprovalRequired: true` and `rightsRecordChanged: false`

The result is written to `admin_audit_logs` with the requesting admin, model, provider response ID, document filename, MIME type and SHA-256 hash. The actual document bytes are not written to Postgres by this function.

**The AI report is a recommendation, not an approval.** It cannot approve, reject, suspend, revoke or publish content. It has no decision action. The admin must compare the report with the original agreement and explicitly use the separate `review` action. A recommendation of `ready_for_human_review` does not mean the licence is approved or legally cleared.

### AI configuration

Set `GEMINI_API_KEY` as a Supabase Edge Function secret. Do not place it in Flutter, React Native, a browser bundle, GitHub source, or a request body. The optional `PAXI_GEMINI_MODEL` secret selects another Gemini model available to your API key; the default is `gemini-4-hydrogen`.

The request uses Gemini's Interactions API with JSON-schema structured output. Gemini processes the uploaded agreement, so only submit documents that PAXI is permitted to share with Google under your applicable account and data terms. Do not assume that an API request is equivalent to zero provider-side retention.

After the Edge Function is deployed, adding or changing its secrets does not require another function deployment. The Gemini key can be created or managed at https://aistudio.google.com/apikey. See Google's key guidance at https://ai.google.dev/gemini-api/docs/api-key and Supabase's Edge Function secrets guide at https://supabase.com/docs/guides/functions/secrets.

## Product rules

- Worldwide licences do not require viewer-country lookup.
- Country restrictions are recorded only when the signed licence requires them.
- Viewer nationality is never a permission field.
- Monetization and subscription access remain separate from distribution rights.
- AI may extract, compare and flag licence details, but cannot make the final licensing decision.

## Current implementation boundary

The AI review endpoint accepts a document inline for analysis and does not create a persistent licence-document archive or public media asset. If PAXI needs permanent document storage, implement it as a dedicated private licence-document store with admin-only access; do not misuse movie/subtitle media types or a public media path for contracts.

The repository's Flutter user app does not currently expose a dedicated admin feature folder. This backend endpoint is ready for the existing admin dashboard to invoke; connect its licence attachment control to the request contract above rather than creating another admin identity or duplicating the dashboard.

## Deployment and verification

Feature branch only. Do not deploy to production until the GitHub checks pass, the admin dashboard is wired to the request contract, the `GEMINI_API_KEY` secret is configured securely, and staging tests confirm admin access, non-admin rejection, file validation, audit logging and no rights-status changes.
