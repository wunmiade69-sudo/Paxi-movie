# PAXI Movie — download and preview backend contract

## Secure authorization

All calls require a valid Supabase access token in the Authorization bearer header. The Edge Functions validate it with Supabase Auth; client-supplied user IDs are not trusted.

### Start a download

POST `/functions/v1/authorize-download`

```json
{ "movieId": "movie-uuid" }
```

The server checks the published movie, ready private media asset, download entitlement, daily limits and title-specific distribution rights. It creates a `download_requests` row and returns a short-lived signed storage URL, `requestId`, content metadata, and:

- `acceptRanges: "bytes"`
- `resumeSupported: true`

The media object is delivered directly from its private storage provider (Cloudflare R2 or Supabase Storage). The Android downloader must preserve the partial file and send standard HTTP `Range: bytes=<offset>-` requests when resuming. It must not restart from byte zero unless the server returns a response that makes resumption unsafe (for example, the object validator changed or the server does not return a valid partial response).

### Renew a paused download

POST `/functions/v1/authorize-download`

```json
{ "requestId": "existing-download-request-uuid" }
```

The same user and authorized request are required. The server rechecks that the movie is still published, its exact download asset is still ready, current Premium or single-film entitlement is valid, and download rights remain active. It then issues a refreshed signed URL for the same object. The client should resume using the existing local file length as its Range offset.

A URL refresh is not a new download entitlement and does not create a second download request. If the user's access or the title's rights have been revoked, renewal is denied.

### Confirm completion or failure

POST `/functions/v1/complete-download`

Completed request:

```json
{
  "requestId": "download-request-uuid",
  "status": "completed",
  "bytesReceived": 734003200
}
```

Failed request:

```json
{
  "requestId": "download-request-uuid",
  "status": "failed",
  "failureReason": "Network connection lost"
}
```

For completion, `bytesReceived` must equal the server-recorded asset `size_bytes`. The endpoint verifies that the request belongs to the authenticated user's PAXI profile and that the saved byte count matches the ready asset before finalizing the database record. A partial or unknown-size file cannot be marked completed through this endpoint. The endpoint reports completion from the client; it is not a cryptographic proof that a hostile client actually retained the bytes.

Single-film download entitlements are consumed only when the completion RPC finalizes a successful purchase-backed download. The database RPC is service-role-only; clients must call the Edge Function, not the RPC directly.

### Preview

POST `/functions/v1/authorize-preview`

```json
{ "assetId": "private-trailer-asset-uuid", "movieId": "movie-uuid" }
```

Or use `episodeId` instead of `movieId`. The server verifies the asset is the exact preview attached to the published title, validates preview rights, and returns a five-minute signed URL. Preview access does not grant full-film streaming or download access.

## HTTP range behavior

Both supported private object stores expose standard GET object delivery, including byte-range retrieval. The app must use the storage URL as returned, pass the Range header to the object store, inspect HTTP 206 and Content-Range on resumed requests, and retain the partial file only when the response matches the expected object and byte offset. Do not proxy the full movie through an Edge Function.

The signed URL expiry and rights expiry are separate: the URL is short-lived and can be refreshed; a rights or entitlement failure must not be bypassed by URL renewal.

## Current verification boundary

GitHub CI type-checks the Edge Functions and runs rights/helper tests. A true end-to-end range test requires a staging R2/Supabase object and valid staging storage credentials. The production catalogue currently has one ready R2 movie asset, but it has no checksum and is production content; it must not be used as an uncontrolled test fixture. Do not deploy or run destructive tests against production as part of this feature branch work.
