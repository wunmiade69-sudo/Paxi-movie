import type { SupabaseClient } from "@supabase/supabase-js";

export type RightsContentType = "movie" | "series" | "episode";
export type RightsPermission = "streaming" | "download" | "preview" | "advertising";
export type RightsMode = "disabled" | "shadow" | "enforce";

export type ContentRightsInput = {
  contentType: RightsContentType;
  contentId: string;
  permission: RightsPermission;
  /**
   * Episode rights take precedence. If no episode record exists, the parent
   * series licence is used as the fallback.
   */
  seriesId?: string;
};

export type RightsDecision = {
  allowed: boolean;
  status: number;
  mode: RightsMode;
  code?: string;
  message?: string;
  validUntil?: string | null;
  shadowed?: boolean;
};

type RightsRecord = {
  id: string;
  territory_mode: string;
  licence_starts_at: string;
  licence_expires_at: string | null;
  status: string;
};

type Evaluation = {
  allowed: boolean;
  status: number;
  code?: string;
  message?: string;
  validUntil?: string | null;
};

export type TerritoryEvaluation = {
  allowed: boolean;
  requiresCountry: boolean;
  code?: string;
};

/**
 * "worldwide" means every territory unless explicit exclusions are listed.
 * "blocklist" has the same exclusion semantics but is named explicitly in
 * the licence record. "allowlist" permits only listed countries.
 */
export function evaluateTerritoryAccess(
  mode: string,
  countryCodes: string[],
  viewerCountry: string | null,
): TerritoryEvaluation {
  const configuredCountries = new Set(
    countryCodes
      .map((code) => code.trim().toUpperCase())
      .filter((code) => /^[A-Z]{2}$/.test(code)),
  );

  if (!["worldwide", "allowlist", "blocklist"].includes(mode)) {
    return { allowed: false, requiresCountry: false, code: "RIGHTS_TERRITORY_CONFIGURATION_INVALID" };
  }

  if (mode === "allowlist" && configuredCountries.size === 0) {
    return { allowed: false, requiresCountry: false, code: "RIGHTS_ALLOWLIST_EMPTY" };
  }

  // No territory entries means there is no geographic restriction for
  // worldwide/blocklist records, so no viewer-country lookup is needed.
  if (configuredCountries.size === 0) {
    return { allowed: true, requiresCountry: false };
  }

  if (!viewerCountry || !/^[A-Z]{2}$/.test(viewerCountry)) {
    return { allowed: false, requiresCountry: true, code: "RIGHTS_COUNTRY_UNVERIFIED" };
  }

  const isListed = configuredCountries.has(viewerCountry);
  const allowed = mode === "allowlist" ? isListed : !isListed;
  return {
    allowed,
    requiresCountry: true,
    code: allowed ? undefined : "RIGHTS_TERRITORY_NOT_ALLOWED",
  };
}

function getMode(): { mode: RightsMode | null; invalid: boolean } {
  const configured = Deno.env.get("PAXI_RIGHTS_ENFORCEMENT_MODE")?.trim().toLowerCase();
  if (!configured) return { mode: "disabled", invalid: false };
  if (configured === "disabled" || configured === "shadow" || configured === "enforce") {
    return { mode: configured, invalid: false };
  }
  return { mode: null, invalid: true };
}

function getTrustedCountry(request: Request): string | null {
  // This header is trusted only when the configured reverse proxy removes
  // caller-supplied copies and injects its own verified country value.
  const headerName = Deno.env.get("PAXI_TRUSTED_COUNTRY_HEADER")?.trim();
  if (!headerName || !/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.test(headerName)) return null;
  const country = request.headers.get(headerName)?.trim().toUpperCase();
  return country && /^[A-Z]{2}$/.test(country) ? country : null;
}

function deny(code: string, message: string, status = 403): Evaluation {
  return { allowed: false, status, code, message };
}

async function findRightsRecords(
  client: SupabaseClient,
  contentType: RightsContentType,
  contentId: string,
): Promise<RightsRecord[]> {
  const foreignKey = contentType === "movie"
    ? "movie_id"
    : contentType === "series"
    ? "series_id"
    : "episode_id";

  const { data, error } = await client
    .from("content_rights")
    .select("id,territory_mode,licence_starts_at,licence_expires_at,status")
    .eq("content_type", contentType)
    .eq(foreignKey, contentId)
    .order("created_at", { ascending: false });

  if (error) throw new Error("Content rights records could not be read");
  return (data ?? []) as RightsRecord[];
}

async function evaluateContentRights(
  client: SupabaseClient,
  request: Request,
  input: ContentRightsInput,
  nowMs: number,
): Promise<Evaluation> {
  let records = await findRightsRecords(client, input.contentType, input.contentId);

  // An episode-level agreement overrides the series agreement. The series
  // record is inherited only when no episode-specific record exists at all.
  if (input.contentType === "episode" && records.length === 0 && input.seriesId) {
    records = await findRightsRecords(client, "series", input.seriesId);
  }

  if (records.length === 0) {
    return deny(
      "RIGHTS_RECORD_REQUIRED",
      "This title is awaiting an approved distribution licence.",
    );
  }

  const activeApproved = records.filter((record) => {
    if (record.status !== "approved") return false;
    const startsAt = Date.parse(record.licence_starts_at);
    const expiresAt = record.licence_expires_at ? Date.parse(record.licence_expires_at) : null;
    return Number.isFinite(startsAt) &&
      startsAt <= nowMs &&
      (expiresAt === null || (Number.isFinite(expiresAt) && expiresAt > nowMs));
  });

  if (activeApproved.length === 0) {
    const hasApprovedRecord = records.some((record) => record.status === "approved");
    return deny(
      hasApprovedRecord ? "RIGHTS_WINDOW_INACTIVE" : "RIGHTS_NOT_APPROVED",
      hasApprovedRecord
        ? "The distribution licence is not currently active."
        : "The distribution licence has not been approved.",
    );
  }

  if (activeApproved.length !== 1) {
    return deny(
      "RIGHTS_CONFIGURATION_CONFLICT",
      "More than one active licence applies to this title. Admin review is required.",
      409,
    );
  }

  const activeRecord = activeApproved[0];
  const { data: permission, error: permissionError } = await client
    .from("content_rights_permissions")
    .select("is_granted,conditions")
    .eq("content_rights_id", activeRecord.id)
    .eq("permission_type", input.permission)
    .maybeSingle();

  if (permissionError) throw new Error("Content rights permissions could not be read");
  if (!permission || permission.is_granted !== true) {
    return deny(
      "RIGHTS_PERMISSION_NOT_GRANTED",
      "The licence does not grant this type of access.",
    );
  }

  // Free-text conditions are not silently interpreted as unrestricted.
  // Until a condition is represented by an enforceable rule, an admin must
  // review it and record an appropriate structured permission.
  if (typeof permission.conditions === "string" && permission.conditions.trim().length > 0) {
    return deny(
      "RIGHTS_PERMISSION_REVIEW_REQUIRED",
      "This licence has access conditions that require admin review.",
    );
  }

  const { data: territoryRows, error: territoryError } = await client
    .from("content_rights_territories")
    .select("country_code")
    .eq("content_rights_id", activeRecord.id);

  if (territoryError) throw new Error("Content rights territories could not be read");

  const countryCodes = (territoryRows ?? [])
    .map((row: { country_code: string }) => row.country_code);
  const territory = evaluateTerritoryAccess(
    activeRecord.territory_mode,
    countryCodes,
    getTrustedCountry(request),
  );

  if (!territory.allowed) {
    if (territory.code === "RIGHTS_COUNTRY_UNVERIFIED") {
      return deny(
        territory.code,
        "A verified country could not be obtained for this title's territory-limited licence.",
        503,
      );
    }
    if (territory.code === "RIGHTS_ALLOWLIST_EMPTY") {
      return deny(
        territory.code,
        "The licence allowlist has no countries configured. Admin review is required.",
      );
    }
    return deny(
      territory.code ?? "RIGHTS_TERRITORY_NOT_ALLOWED",
      "This title is not licensed for the current territory.",
    );
  }

  return {
    allowed: true,
    status: 200,
    validUntil: activeRecord.licence_expires_at,
  };
}

/**
 * Checks one title/action against an approved licence.
 *
 * disabled: backwards-compatible during development; no registry lookup.
 * shadow: evaluate and log denials but never interrupt playback/downloads.
 * enforce: reject requests that do not satisfy the approved rights record.
 */
export async function checkContentRights(
  client: SupabaseClient,
  request: Request,
  input: ContentRightsInput,
): Promise<RightsDecision> {
  const configured = getMode();

  if (configured.invalid || !configured.mode) {
    return {
      allowed: false,
      status: 503,
      mode: "enforce",
      code: "RIGHTS_CONFIGURATION_INVALID",
      message: "Content rights enforcement is misconfigured.",
    };
  }

  const mode = configured.mode;
  if (mode === "disabled") return { allowed: true, status: 200, mode };

  let evaluation: Evaluation;
  try {
    evaluation = await evaluateContentRights(client, request, input, Date.now());
  } catch {
    evaluation = deny(
      "RIGHTS_CHECK_UNAVAILABLE",
      "Content distribution rights could not be verified. Please try again.",
      503,
    );
  }

  if (evaluation.allowed) return { ...evaluation, mode };

  if (mode === "shadow") {
    console.warn("[PAXI_RIGHTS_SHADOW_DENIAL]", {
      contentType: input.contentType,
      contentId: input.contentId,
      permission: input.permission,
      code: evaluation.code,
    });
    return { ...evaluation, allowed: true, status: 200, mode, shadowed: true };
  }

  return { ...evaluation, mode };
}

/**
 * Prevent a signed media URL from outliving the active licence.
 */
export function limitSignedUrlLifetimeSeconds(
  maximumSeconds: number,
  validUntil?: string | null,
  nowMs = Date.now(),
): number {
  if (!validUntil) return maximumSeconds;
  const expiresAt = Date.parse(validUntil);
  if (!Number.isFinite(expiresAt)) return 0;
  return Math.max(0, Math.min(maximumSeconds, Math.floor((expiresAt - nowMs) / 1000)));
}
