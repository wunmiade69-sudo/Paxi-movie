import { createAdminClient } from "../_shared/admin.ts";
import { json, optionsResponse } from "../_shared/http.ts";

type ContentType = "movie" | "series" | "episode";
type PermissionType = "streaming" | "download" | "preview" | "advertising";
type RightsStatus = "draft" | "pending_review" | "approved" | "suspended" | "expired" | "revoked";

const CONTENT_TYPES = new Set<ContentType>(["movie", "series", "episode"]);
const PERMISSION_TYPES: PermissionType[] = ["streaming", "download", "preview", "advertising"];
const TERRITORY_MODES = new Set(["worldwide", "allowlist", "blocklist"]);
const COUNTRY_CODE = /^[A-Z]{2}$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function textValue(value: unknown, min: number, max: number): string | null {
  if (typeof value !== "string") return null;
  const normalized = value.trim();
  return normalized.length >= min && normalized.length <= max ? normalized : null;
}

function parseDate(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const time = Date.parse(value);
  return Number.isFinite(time) ? new Date(time).toISOString() : null;
}

function validExpiry(start: string, end: string | null): boolean {
  return end === null || Date.parse(end) > Date.parse(start);
}

function corsJson(body: unknown, status = 200) {
  return json(body, status);
}

type AdminContext = {
  db: NonNullable<ReturnType<typeof createAdminClient>>;
  user: { id: string };
  profile: { id: string; role: string };
};
type AdminResult = AdminContext | { error: Response };

async function requireAdmin(request: Request): Promise<AdminResult> {
  const authorization = request.headers.get("Authorization") ?? "";
  const match = authorization.match(/^Bearer\s+([^\s]+)$/i);
  if (!match) return { error: corsJson({ error: "Sign in to continue." }, 401) };

  const db = createAdminClient();
  if (!db) return { error: corsJson({ error: "Admin service is not configured." }, 503) };

  // Verify the actual token with Supabase Auth. Never trust decoded JWT role
  // or user metadata supplied by the client.
  const { data: authData, error: authError } = await db.auth.getUser(match[1]);
  if (authError || !authData.user) {
    return { error: corsJson({ error: "Your session has expired. Sign in again." }, 401) };
  }

  const { data: profile, error: profileError } = await db.from("profiles")
    .select("id,role").eq("user_id", authData.user.id).maybeSingle();
  if (profileError) return { error: corsJson({ error: "Admin permissions could not be checked." }, 503) };
  if (profile?.role !== "admin") {
    return { error: corsJson({ error: "You do not have permission to manage content rights." }, 403) };
  }

  return { db, user: authData.user, profile };
}

function contentKey(contentType: ContentType): string {
  return contentType === "movie" ? "movie_id" : contentType === "series" ? "series_id" : "episode_id";
}

async function contentExists(db: NonNullable<ReturnType<typeof createAdminClient>>, contentType: ContentType, contentId: string) {
  const table = contentType === "movie" ? "movies" : contentType === "series" ? "series" : "episodes";
  const { data, error } = await db.from(table).select("id").eq("id", contentId).maybeSingle();
  if (error) throw new Error("The selected catalogue title could not be checked.");
  return Boolean(data);
}

async function listRights(db: NonNullable<ReturnType<typeof createAdminClient>>, body: Record<string, unknown>) {
  const limit = Math.min(100, Math.max(1, Number(body.limit) || 50));
  const { data, error } = await db.from("content_rights")
    .select("id,content_type,movie_id,series_id,episode_id,rights_holder,licensor_name,licence_reference,licence_document_asset_id,territory_mode,licence_starts_at,licence_expires_at,status,review_notes,approved_at,created_at,updated_at,content_rights_permissions(permission_type,is_granted,conditions),content_rights_territories(country_code)")
    .order("updated_at", { ascending: false })
    .limit(limit);
  if (error) throw new Error("The rights register could not be loaded.");

  const rows = data ?? [];
  const movieIds = rows.filter(r => r.movie_id).map(r => r.movie_id);
  const seriesIds = rows.filter(r => r.series_id).map(r => r.series_id);
  const episodeIds = rows.filter(r => r.episode_id).map(r => r.episode_id);
  const [movies, series, episodes] = await Promise.all([
    movieIds.length ? db.from("movies").select("id,title").in("id", movieIds) : Promise.resolve({ data: [] }),
    seriesIds.length ? db.from("series").select("id,title").in("id", seriesIds) : Promise.resolve({ data: [] }),
    episodeIds.length ? db.from("episodes").select("id,title,series_id").in("id", episodeIds) : Promise.resolve({ data: [] }),
  ]);
  const titleMap = new Map<string, string>();
  for (const row of movies.data ?? []) titleMap.set(row.id, row.title);
  for (const row of series.data ?? []) titleMap.set(row.id, row.title);
  for (const row of episodes.data ?? []) titleMap.set(row.id, row.title);
  return rows.map(row => ({
    ...row,
    content_title: titleMap.get(row.movie_id ?? row.series_id ?? row.episode_id) ?? "Unknown title",
  }));
}

async function listCatalogue(db: NonNullable<ReturnType<typeof createAdminClient>>, body: Record<string, unknown>) {
  const type = body.contentType;
  if (typeof type !== "string" || !CONTENT_TYPES.has(type as ContentType)) {
    throw new Error("Choose movies, series or episodes.");
  }
  const search = typeof body.search === "string" ? body.search.trim().slice(0, 80) : "";
  const limit = Math.min(100, Math.max(1, Number(body.limit) || 50));
  const table = type === "movie" ? "movies" : type === "series" ? "series" : "episodes";
  let query = db.from(table).select(type === "episode" ? "id,title,series_id,status,is_published" : "id,title,status,is_published")
    .order("title", { ascending: true }).limit(limit);
  if (search) query = query.ilike("title", `%${search.replace(/[%_\\]/g, "\\$&")}%`);
  const { data, error } = await query;
  if (error) throw new Error("The catalogue could not be searched.");
  return data ?? [];
}

async function saveDraft(db: NonNullable<ReturnType<typeof createAdminClient>>, profileId: string, body: Record<string, unknown>) {
  const contentType = body.contentType as ContentType;
  const contentId = typeof body.contentId === "string" ? body.contentId : "";
  if (!CONTENT_TYPES.has(contentType) || !UUID.test(contentId)) throw new Error("Select a valid catalogue title.");

  const rightsHolder = textValue(body.rightsHolder, 2, 200);
  const licensorName = body.licensorName === null || body.licensorName === "" ? null : textValue(body.licensorName, 2, 200);
  const licenceReference = textValue(body.licenceReference, 2, 200);
  const startsAt = parseDate(body.licenceStartsAt);
  const expiresAt = body.licenceExpiresAt === null || body.licenceExpiresAt === "" ? null : parseDate(body.licenceExpiresAt);
  const territoryMode = typeof body.territoryMode === "string" ? body.territoryMode : "";
  if (!rightsHolder || !licenceReference || !startsAt || !validExpiry(startsAt, expiresAt)) {
    throw new Error("Enter a rights holder, licence reference and valid licence dates.");
  }
  if (body.licensorName && !licensorName) throw new Error("The licensor name must be between 2 and 200 characters.");
  if (!TERRITORY_MODES.has(territoryMode)) throw new Error("Choose a valid territory mode.");
  if (!await contentExists(db, contentType, contentId)) throw new Error("That title does not exist in the PAXI catalogue.");

  const rawCountries = Array.isArray(body.countryCodes) ? body.countryCodes : [];
  const countries = [...new Set(rawCountries.map(v => typeof v === "string" ? v.trim().toUpperCase() : "").filter(v => COUNTRY_CODE.test(v)))];
  if (rawCountries.length !== countries.length) throw new Error("Enter valid two-letter ISO country codes without duplicates.");
  if (territoryMode === "allowlist" && countries.length === 0) throw new Error("An allowlist must contain at least one country.");

  const rawPermissions = body.permissions;
  if (!rawPermissions || typeof rawPermissions !== "object" || Array.isArray(rawPermissions)) {
    throw new Error("Set the permissions granted by this licence.");
  }
  const permissionRows = PERMISSION_TYPES.map(permissionType => {
    const value = (rawPermissions as Record<string, unknown>)[permissionType];
    if (!value || typeof value !== "object" || typeof (value as Record<string, unknown>).granted !== "boolean") {
      throw new Error("Set an explicit permission for streaming, download, preview and advertising.");
    }
    const conditions = (value as Record<string, unknown>).conditions;
    if (conditions !== undefined && conditions !== null && typeof conditions !== "string") {
      throw new Error("Permission conditions must be plain text.");
    }
    if (typeof conditions === "string" && conditions.length > 4000) throw new Error("Permission conditions are too long.");
    return {
      permission_type: permissionType,
      is_granted: (value as Record<string, unknown>).granted as boolean,
      conditions: typeof conditions === "string" && conditions.trim() ? conditions.trim() : null,
    };
  });

  const recordId = typeof body.id === "string" && UUID.test(body.id) ? body.id : null;
  const contentField = contentKey(contentType);
  const payload: Record<string, unknown> = {
    content_type: contentType,
    movie_id: contentType === "movie" ? contentId : null,
    series_id: contentType === "series" ? contentId : null,
    episode_id: contentType === "episode" ? contentId : null,
    rights_holder: rightsHolder,
    licensor_name: licensorName,
    licence_reference: licenceReference,
    territory_mode: territoryMode,
    licence_starts_at: startsAt,
    licence_expires_at: expiresAt,
    status: "draft",
    updated_at: new Date().toISOString(),
  };

  let saved;
  if (recordId) {
    const { data: existing, error: existingError } = await db.from("content_rights")
      .select("id,status").eq("id", recordId).maybeSingle();
    if (existingError) throw new Error("The existing rights record could not be checked.");
    if (!existing || existing.status !== "draft") throw new Error("Only draft rights records can be edited.");
    const { data, error } = await db.from("content_rights").update(payload).eq("id", recordId).select("id").single();
    if (error) throw new Error("The draft could not be updated.");
    saved = data;
  } else {
    payload.created_by = profileId;
    const { data, error } = await db.from("content_rights").insert(payload).select("id").single();
    if (error) throw new Error("The rights draft could not be created.");
    saved = data;
  }

  // Child rows are replaced only while the parent remains a draft. A partial
  // failure leaves the record in draft, never approved.
  const { error: deletePermissionsError } = await db.from("content_rights_permissions").delete().eq("content_rights_id", saved.id);
  if (deletePermissionsError) throw new Error("The draft was saved, but its permissions could not be updated.");
  const { error: insertPermissionsError } = await db.from("content_rights_permissions")
    .insert(permissionRows.map(row => ({ ...row, content_rights_id: saved.id })));
  if (insertPermissionsError) throw new Error("The draft was saved, but its permissions could not be saved.");

  const { error: deleteTerritoriesError } = await db.from("content_rights_territories").delete().eq("content_rights_id", saved.id);
  if (deleteTerritoriesError) throw new Error("The draft was saved, but its territory list could not be updated.");
  if (countries.length) {
    const { error: insertTerritoriesError } = await db.from("content_rights_territories")
      .insert(countries.map(country_code => ({ content_rights_id: saved.id, country_code })));
    if (insertTerritoriesError) throw new Error("The draft was saved, but its territory list could not be saved.");
  }

  return { id: saved.id, status: "draft", contentType, contentId };
}

async function submitForReview(db: NonNullable<ReturnType<typeof createAdminClient>>, id: string) {
  if (!UUID.test(id)) throw new Error("Invalid rights record.");
  const { data, error } = await db.from("content_rights").update({
    status: "pending_review",
    updated_at: new Date().toISOString(),
  }).eq("id", id).eq("status", "draft").select("id,status").maybeSingle();
  if (error) throw new Error("The rights draft could not be submitted.");
  if (!data) throw new Error("Only a saved draft can be submitted for review.");
  return data;
}

async function reviewRights(db: NonNullable<ReturnType<typeof createAdminClient>>, profileId: string, body: Record<string, unknown>) {
  const id = typeof body.id === "string" ? body.id : "";
  const decision = body.decision;
  const note = typeof body.note === "string" ? body.note.trim().slice(0, 6000) : null;
  if (!UUID.test(id)) throw new Error("Invalid rights record.");
  if (!["approve", "suspend", "revoke"].includes(String(decision))) throw new Error("Choose approve, suspend or revoke.");

  const { data: record, error: recordError } = await db.from("content_rights")
    .select("id,content_type,movie_id,series_id,episode_id,territory_mode,licence_starts_at,licence_expires_at,status")
    .eq("id", id).maybeSingle();
  if (recordError || !record) throw new Error("The rights record could not be found.");

  if (decision === "approve") {
    if (record.status !== "pending_review") throw new Error("Only submitted records can be approved.");
    const now = Date.now();
    const start = Date.parse(record.licence_starts_at);
    const expiry = record.licence_expires_at ? Date.parse(record.licence_expires_at) : null;
    if (!Number.isFinite(start) || start > now || (expiry !== null && (!Number.isFinite(expiry) || expiry <= now))) {
      throw new Error("This licence is not currently within its valid date range.");
    }

    const { data: permissions, error: permissionError } = await db.from("content_rights_permissions")
      .select("permission_type,is_granted,conditions").eq("content_rights_id", id);
    if (permissionError) throw new Error("Licence permissions could not be checked.");
    const byType = new Map((permissions ?? []).map(p => [p.permission_type, p]));
    for (const type of PERMISSION_TYPES) {
      if (!byType.has(type)) throw new Error("All four permissions must be explicitly recorded before approval.");
      const permission = byType.get(type);
      if (!permission) throw new Error("All four permissions must be explicitly recorded before approval.");
      if (permission.is_granted && permission.conditions) {
        throw new Error(`The ${type} permission has conditions. These must be resolved before approval.`);
      }
    }

    const { data: territories, error: territoryError } = await db.from("content_rights_territories")
      .select("country_code").eq("content_rights_id", id);
    if (territoryError) throw new Error("Licence territories could not be checked.");
    if (record.territory_mode === "allowlist" && (!territories || territories.length === 0)) {
      throw new Error("An allowlist must contain at least one country.");
    }

    const contentId = record.movie_id ?? record.series_id ?? record.episode_id;
    if (!contentId) throw new Error("The rights record is missing its catalogue title.");
    const overlapQuery = db.from("content_rights")
      .select("id,licence_starts_at,licence_expires_at");
    const titleQuery = record.content_type === "movie"
      ? overlapQuery.eq("movie_id", contentId)
      : record.content_type === "series"
      ? overlapQuery.eq("series_id", contentId)
      : overlapQuery.eq("episode_id", contentId);
    const { data: existing, error: overlapError } = await titleQuery
      .eq("status", "approved").neq("id", id);
    if (overlapError) throw new Error("Existing approved licences could not be checked.");
    const currentStart = Date.parse(record.licence_starts_at);
    const currentEnd = record.licence_expires_at ? Date.parse(record.licence_expires_at) : Number.POSITIVE_INFINITY;
    const overlap = (existing ?? []).some(other => {
      const otherStart = Date.parse(other.licence_starts_at);
      const otherEnd = other.licence_expires_at ? Date.parse(other.licence_expires_at) : Number.POSITIVE_INFINITY;
      return currentStart < otherEnd && otherStart < currentEnd;
    });
    if (overlap) throw new Error("Another approved licence overlaps this date range. Resolve the existing record first.");
  } else if (decision === "suspend") {
    if (record.status !== "approved") throw new Error("Only approved rights records can be suspended.");
  } else if (record.status !== "approved" && record.status !== "suspended") {
    throw new Error("Only approved or suspended rights records can be revoked.");
  }

  const nextStatus: RightsStatus = decision === "approve" ? "approved" : decision === "suspend" ? "suspended" : "revoked";
  const update: Record<string, unknown> = {
    status: nextStatus,
    review_notes: note,
    updated_at: new Date().toISOString(),
  };
  if (decision === "approve") {
    update.approved_by = profileId;
    update.approved_at = new Date().toISOString();
  }
  const { data, error } = await db.from("content_rights").update(update).eq("id", id).select("id,status,approved_at").single();
  if (error) throw new Error("The rights review decision could not be saved.");
  return data;
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return optionsResponse();
  if (request.method !== "POST") return corsJson({ error: "Method not allowed." }, 405);

  const auth = await requireAdmin(request);
  if ("error" in auth) return auth.error;

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return corsJson({ error: "Invalid request body." }, 400);
  }
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return corsJson({ error: "Invalid request body." }, 400);
  }

  const input = body as Record<string, unknown>;
  const action = input.action;
  try {
    let result: unknown;
    if (action === "list") {
      result = await listRights(auth.db, input);
    } else if (action === "catalogue") {
      result = await listCatalogue(auth.db, input);
    } else if (action === "save_draft") {
      result = await saveDraft(auth.db, auth.profile.id, input);
    } else if (action === "submit_for_review") {
      result = await submitForReview(auth.db, typeof input.id === "string" ? input.id : "");
    } else if (action === "review") {
      result = await reviewRights(auth.db, auth.profile.id, input);
    } else {
      return corsJson({ error: "Unknown content-rights action." }, 400);
    }
    return corsJson({ data: result });
  } catch (error) {
    return corsJson({ error: error instanceof Error ? error.message : "Content rights request failed." }, 400);
  }
});
