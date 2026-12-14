import { getVerifiedUserId } from "../_shared/auth.ts";
import { createAdminClient } from "../_shared/admin.ts";
import { json, optionsResponse } from "../_shared/http.ts";
import { checkContentRights, limitSignedUrlLifetimeSeconds } from "../_shared/rights.ts";
import { signDownloadUrl } from "../_shared/storage.ts";

type DownloadSource = "free" | "purchase" | "pass";
type Decision = {
  ok: boolean;
  code?: string;
  error?: string;
  requestId?: string;
  storageProvider?: string;
  storageKey?: string;
  contentType?: string;
  contentLength?: number | null;
  filename?: string;
  movieTitle?: string;
  expiresAt?: string;
  amountKobo?: number;
  currency?: string;
  premiumRequired?: boolean;
  source?: "free" | "purchase" | "pass";
  passExpiresAt?: string | null;
  serverNow?: string;
};

function statusFor(code?: string) {
  if (["MOVIE_NOT_FOUND", "MOVIE_UNAVAILABLE", "ASSET_UNAVAILABLE"].includes(code ?? "")) return 404;
  if (["NOT_DOWNLOADABLE", "DOWNLOAD_IN_PROGRESS", "DOWNLOAD_AUTH_EXPIRED"].includes(code ?? "")) return 409;
  if (["PAYMENT_REQUIRED", "PREMIUM_REQUIRED", "VIP_REQUIRED"].includes(code ?? "")) return 402;
  if (code === "FILE_TOO_LARGE") return 413;
  if (["DAILY_LIMIT", "DOWNLOAD_LIMIT", "DAILY_ATTEMPT_LIMIT"].includes(code ?? "")) return 429;
  if (code === "PROFILE_NOT_FOUND") return 500;
  return 400;
}

function isUuid(value: unknown): value is string {
  return typeof value === "string" && /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

function rightsDeniedResponse(decision: { code?: string; message?: string; status: number }) {
  return json({
    error: decision.message ?? "This download is not permitted by the distribution licence.",
    code: decision.code,
  }, decision.status);
}

async function refreshAuthorizedDownload(
  requestId: string,
  userId: string,
  db: NonNullable<ReturnType<typeof createAdminClient>>,
  request: Request,
) {
  const now = new Date();
  const { data: profile, error: profileError } = await db.from("profiles")
    .select("id").eq("user_id", userId).maybeSingle();
  if (profileError || !profile?.id) {
    return json({ error: "Your PAXI profile could not be verified" }, 403);
  }

  const { data: requestRow, error: requestError } = await db.from("download_requests")
    .select("id,profile_id,media_asset_id,movie_id,access_source,movie_entitlement_id,status,authorization_expires_at")
    .eq("id", requestId).eq("profile_id", profile.id).eq("status", "authorized").maybeSingle();
  if (requestError) return json({ error: "Your download session could not be checked" }, 503);

  if (!requestRow) {
    return json({
      error: "This download session is no longer available. Start the download again.",
      code: "DOWNLOAD_AUTH_EXPIRED",
      serverNow: now.toISOString(),
    }, 409);
  }

  const { data: movie, error: movieError } = await db.from("movies")
    .select("id,title,status,is_published,download_asset_id,is_premium,download_price_kobo")
    .eq("id", requestRow.movie_id).maybeSingle();
  if (movieError) return json({ error: "Movie availability could not be checked" }, 503);
  if (!movie || movie.status !== "published" || movie.is_published !== true || movie.download_asset_id !== requestRow.media_asset_id) {
    return json({ error: "This movie is no longer available for download", code: "MOVIE_UNAVAILABLE" }, 404);
  }

  const rights = await checkContentRights(db, request, {
    contentType: "movie",
    contentId: movie.id,
    permission: "download",
  });
  if (!rights.allowed) {
    await db.from("download_requests").update({
      status: "failed",
      failure_reason: "Content rights check failed: " + (rights.code ?? "unknown"),
    }).eq("id", requestRow.id);
    return rightsDeniedResponse(rights);
  }

  const { data: asset, error: assetError } = await db.from("media_assets")
    .select("id,storage_provider,storage_key,mime_type,size_bytes,original_filename,status,is_private,media_type")
    .eq("id", requestRow.media_asset_id).maybeSingle();
  if (assetError) return json({ error: "Movie file could not be checked" }, 503);
  if (!asset || asset.status !== "ready" || asset.is_private !== true || asset.media_type !== "movie") {
    return json({ error: "The saved movie file is no longer ready", code: "ASSET_UNAVAILABLE" }, 404);
  }

  const source = requestRow.access_source as DownloadSource;
  let passExpiresAt: string | null = null;

  if (source === "pass") {
    const { data: pass, error: passError } = await db.from("pass_entitlements")
      .select("expires_at").eq("profile_id", profile.id).eq("plan_code", "monthly")
      .is("revoked_at", null).lte("starts_at", now.toISOString()).gt("expires_at", now.toISOString())
      .order("expires_at", { ascending: false }).limit(1).maybeSingle();
    if (passError) return json({ error: "PAXI Premium access could not be checked" }, 503);
    if (!pass) {
      return json({ error: "Your PAXI Premium access has expired. Renew Premium to continue this download.", code: "PREMIUM_REQUIRED" }, 402);
    }
    passExpiresAt = pass.expires_at;
  } else if (source === "purchase") {
    if (!requestRow.movie_entitlement_id) {
      return json({ error: "The movie download credit could not be verified" }, 403);
    }
    const { data: entitlement, error: entitlementError } = await db.from("movie_entitlements")
      .select("id").eq("id", requestRow.movie_entitlement_id).eq("profile_id", profile.id).eq("movie_id", movie.id)
      .is("revoked_at", null).is("downloaded_at", null)
      .or(`expires_at.is.null,expires_at.gt.${now.toISOString()}`).maybeSingle();
    if (entitlementError) return json({ error: "The movie purchase could not be checked" }, 503);
    if (!entitlement) return json({ error: "The single-film download credit is no longer available" }, 402);
  } else if (source === "free") {
    if (movie.is_premium === true || Number(movie.download_price_kobo ?? 0) > 0) {
      return json({ error: "This movie now requires PAXI Premium or a single-film purchase.", code: "PAYMENT_REQUIRED" }, 402);
    }
  } else {
    return json({ error: "The download access type could not be verified" }, 403);
  }

  // A paused transfer may outlive its previous signed URL. Revalidate the
  // user's current entitlement above, then renew the same authorized session
  // for another six hours so the client can resume with an HTTP Range request.
  const refreshedAuthorizationExpiry = new Date(now.getTime() + 21_600_000).toISOString();
  const { data: refreshedRequest, error: refreshError } = await db.from("download_requests")
    .update({ authorization_expires_at: refreshedAuthorizationExpiry })
    .eq("id", requestRow.id).eq("profile_id", profile.id).eq("status", "authorized")
    .select("id").maybeSingle();
  if (refreshError || !refreshedRequest?.id) {
    return json({ error: "The download session could not be renewed. Please try again." }, 409);
  }

  const expiresInSeconds = limitSignedUrlLifetimeSeconds(
    21_600,
    rights.validUntil,
    now.getTime(),
  );
  if (expiresInSeconds < 1) {
    return json({ error: "The distribution licence has ended", code: "RIGHTS_WINDOW_INACTIVE" }, 403);
  }

  let signedUrl: string;
  try {
    signedUrl = await signDownloadUrl(
      { storage_provider: asset.storage_provider, storage_key: asset.storage_key },
      expiresInSeconds,
    );
  } catch {
    return json({ error: "A secure download link could not be refreshed. Please try again." }, 503);
  }

  return json({
    requestId: requestRow.id,
    url: signedUrl,
    acceptRanges: "bytes",
    resumeSupported: true,
    expiresAt: refreshedAuthorizationExpiry,
    urlExpiresAt: new Date(now.getTime() + expiresInSeconds * 1000).toISOString(),
    contentType: asset.mime_type,
    contentLength: asset.size_bytes ?? undefined,
    filename: asset.original_filename ?? `${movie.title}.mp4`,
    source,
    passExpiresAt,
    serverNow: now.toISOString(),
  });
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return optionsResponse();
  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const db = createAdminClient();
  if (!db) return json({ error: "Download authorization is not configured" }, 503);

  const userId = await getVerifiedUserId(request, db);
  if (!userId) return json({ error: "A valid authenticated session is required" }, 401);

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json({ error: "Invalid request body" }, 400);
  }

  const requestId = (body as Record<string, unknown> | null)?.requestId;
  if (requestId !== undefined) {
    if (!isUuid(requestId)) return json({ error: "Invalid download session" }, 400);
    return await refreshAuthorizedDownload(requestId, userId, db, request);
  }

  const movieId = typeof (body as Record<string, unknown> | null)?.movieId === "string"
    ? String((body as Record<string, unknown>).movieId).trim()
    : "";
  if (!movieId) return json({ error: "movieId is required" }, 400);

  const { data, error } = await db.rpc("authorize_download_check", {
    p_user_id: userId,
    p_movie_id: movieId,
  });
  if (error) return json({ error: "Download eligibility could not be checked" }, 500);

  const decision = data as Decision | null;
  if (!decision?.ok) {
    return json({
      error: decision?.error ?? "Download is not available",
      code: decision?.code,
      amountKobo: decision?.amountKobo,
      currency: decision?.currency,
      premiumRequired: decision?.premiumRequired ?? false,
      serverNow: decision?.serverNow,
    }, statusFor(decision?.code));
  }

  if (!decision.requestId || !decision.storageKey) {
    return json({ error: "Download authorization returned an invalid response" }, 500);
  }

  const rights = await checkContentRights(db, request, {
    contentType: "movie",
    contentId: movieId,
    permission: "download",
  });

  if (!rights.allowed) {
    await db.from("download_requests").update({
      status: "failed",
      failure_reason: "Content rights check failed: " + (rights.code ?? "unknown"),
    }).eq("id", decision.requestId);
    return rightsDeniedResponse(rights);
  }

  const expiresInSeconds = limitSignedUrlLifetimeSeconds(21_600, rights.validUntil);
  if (expiresInSeconds < 1) {
    await db.from("download_requests").update({
      status: "failed",
      failure_reason: "The distribution licence has ended",
    }).eq("id", decision.requestId);
    return json({ error: "The distribution licence has ended", code: "RIGHTS_WINDOW_INACTIVE" }, 403);
  }

  let signedUrl: string;
  try {
    signedUrl = await signDownloadUrl({
      storage_provider: decision.storageProvider ?? "",
      storage_key: decision.storageKey,
    }, expiresInSeconds);
  } catch {
    await db.from("download_requests").update({
      status: "failed",
      failure_reason: "Signed URL creation failed",
    }).eq("id", decision.requestId);
    return json({ error: "Download authorization failed" }, 500);
  }

  return json({
    requestId: decision.requestId,
    url: signedUrl,
    acceptRanges: "bytes",
    resumeSupported: true,
    expiresAt: decision.expiresAt ?? new Date(Date.now() + expiresInSeconds * 1000).toISOString(),
    urlExpiresAt: new Date(Date.now() + expiresInSeconds * 1000).toISOString(),
    contentType: decision.contentType,
    contentLength: decision.contentLength ?? undefined,
    filename: decision.filename ?? `${decision.movieTitle ?? "movie"}.mp4`,
    source: decision.source,
    passExpiresAt: decision.passExpiresAt ?? null,
    serverNow: decision.serverNow,
  });
});
