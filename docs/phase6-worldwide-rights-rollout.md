# PAXI Phase 6 — Worldwide content-rights rollout

## Product rule

PAXI is a worldwide entertainment service. Viewer nationality is never an access rule. A viewer in Nigeria may watch a US, Korean, Japanese, Nigerian, or other title whenever PAXI has the relevant distribution rights.

A licence is evaluated per title and per action (streaming, download, preview, advertising). The default territory mode in a rights record is `worldwide`. Country data is consulted only when that licence contains actual territory restrictions.

## Edge Function rollout modes

Set the Edge Function secret `PAXI_RIGHTS_ENFORCEMENT_MODE` to one of:

- `disabled` — no rights lookup. This is the code default and preserves current behavior.
- `shadow` — evaluate rights and log every would-be denial; users are not blocked.
- `enforce` — enforce approved, in-date rights and explicit action permissions.

Keep production in `disabled` until the branch is reviewed and deployed. Move to `shadow` only after the functions are deployed and log review is available. Move to `enforce` only after existing catalogue titles have approved records and the admin publication flow requires rights approval for new titles.

## Territory verification

The function reads a country only from the request header named by `PAXI_TRUSTED_COUNTRY_HEADER`. Do not set this secret until the configured gateway is confirmed to remove any caller-supplied copy of that header and inject its own verified value.

No country lookup is required for an unrestricted `worldwide` record or an empty `blocklist`. An allowlist or a non-empty exclusion list requires a verified country; if the gateway cannot provide one, enforcement fails closed for that restricted title only. It does not affect unrestricted worldwide titles.

## Licence evaluation

- Only one currently active approved record may apply to a title. Overlapping active records fail closed and require admin review.
- Episode-specific rights override the series record. The series record is inherited only when no episode-specific record exists.
- The requested action must have an explicit permission row with `is_granted = true`.
- Non-empty free-text permission conditions require admin review; they are not assumed to be unrestricted.
- Signed media URLs are capped so they cannot outlive the licence expiry time.
- Existing premium, free, and single-film purchase rules remain separate from geographic licensing.

## Current rollout state

The rights registry exists in Supabase, but the rights tables currently contain no records. The three authorization functions have therefore been updated in this feature branch only. No production Edge Function, database migration, secret, or catalogue record has been changed by this implementation step.
