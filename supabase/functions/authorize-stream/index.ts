import { getVerifiedUserId } from "../_shared/auth.ts";
import { createAdminClient } from "../_shared/admin.ts";
import { json, optionsResponse } from "../_shared/http.ts";
import { checkContentRights, limitSignedUrlLifetimeSeconds } from "../_shared/rights.ts";
import { signDownloadUrl } from "../_shared/storage.ts";

const STREAM_URL_SECONDS = 6 * 60 * 60;
const VIDEO_CONTENT_TYPE = /^video\/(mp4|x-m4v|quicktime|webm|x-matroska|matroska)$/i;
function validId(v: unknown): v is string {
  return typeof v === "string" && /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(v);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return optionsResponse();
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const db = createAdminClient();
  if (!db) return json({ error: "Streaming authorization is not configured" }, 503);

  const userId = await getVerifiedUserId(req, db);
  if (!userId) return json({ error: "A valid authenticated session is required to watch this film" }, 401);

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return json({ error: "Invalid request body" }, 400);
  }

  const movieId = (body as Record<string, unknown> | null)?.movieId;
  if (!validId(movieId)) return json({ error: "A valid movieId is required" }, 400);

  const { data: movie, error: movieError } = await db.from("movies")
    .select("id,title,is_premium,is_published,status,download_price_kobo,download_asset_id,duration_seconds")
    .eq("id", movieId).maybeSingle();

  if (movieError) return json({ error: "Movie availability could not be checked" }, 500);
  if (!movie || movie.is_published !== true || movie.status !== "published") {
    return json({ error: "This movie is not currently available", code: "MOVIE_UNAVAILABLE" }, 404);
  }

  const rights = await checkContentRights(db, req, {
    contentType: "movie",
    contentId: movieId,
    permission: "streaming",
  });
  if (!rights.allowed) {
    return json({ error: rights.message ?? "Streaming is not permitted for this title", code: rights.code }, rights.status);
  }

  if (!movie.download_asset_id) {
    return json({ error: "Online playback has not been prepared for this movie", code: "STREAM_NOT_READY" }, 409);
  }

  const requiresPremium = movie.is_premium === true || Number(movie.download_price_kobo ?? 0) > 0;
  let accessSource: "free" | "premium" = "free";

  if (requiresPremium) {
    const { data: profile, error: profileError } = await db.from("profiles")
      .select("id").eq("user_id", userId).maybeSingle();
    if (profileError) return json({ error: "Account access could not be checked" }, 500);
    if (!profile?.id) return json({ error: "Your PAXI profile is not available" }, 403);

    const now = new Date().toISOString();
    const { data: entitlement, error: entitlementError } = await db.from("pass_entitlements")
      .select("id,expires_at").eq("profile_id", profile.id).eq("plan_code", "monthly")
      .is("revoked_at", null).lte("starts_at", now).gt("expires_at", now)
      .order("expires_at", { ascending: false }).limit(1).maybeSingle();

    if (entitlementError) return json({ error: "PAXI Premium status could not be checked" }, 500);
    if (!entitlement) {
      return json({
        error: "PAXI Premium is required to stream this film. A single-film purchase covers one offline download.",
        code: "PREMIUM_REQUIRED",
      }, 402);
    }
    accessSource = "premium";
  }

  const { data: asset, error: assetError } = await db.from("media_assets")
    .select("storage_provider,storage_key,mime_type,size_bytes,status,media_type,is_private,original_filename")
    .eq("id", movie.download_asset_id).maybeSingle();

  if (assetError) return json({ error: "Movie media could not be checked" }, 500);
  if (!asset || asset.status !== "ready" || asset.media_type !== "movie" || asset.is_private !== true) {
    return json({ error: "Secure streaming media is not ready", code: "STREAM_NOT_READY" }, 409);
  }

  const contentType = typeof asset.mime_type === "string" ? asset.mime_type.trim() : "";
  if (!VIDEO_CONTENT_TYPE.test(contentType)) {
    return json({ error: "The movie has an unsupported streaming format", code: "UNSUPPORTED_MEDIA" }, 415);
  }

  const urlLifetime = limitSignedUrlLifetimeSeconds(STREAM_URL_SECONDS, rights.validUntil);
  if (urlLifetime < 1) {
    return json({ error: "The distribution licence has ended", code: "RIGHTS_WINDOW_INACTIVE" }, 403);
  }

  let url: string;
  try {
    url = await signDownloadUrl(
      { storage_provider: asset.storage_provider, storage_key: asset.storage_key },
      urlLifetime,
    );
  } catch {
    return json({ error: "A secure playback link could not be created" }, 503);
  }

  const safeTitle = String(movie.title ?? "PAXI Movie")
    .replace(/[\\/:*?"<>|]+/g, " ").trim().slice(0, 120) || "PAXI Movie";

  return json({
    movieId: movie.id,
    title: safeTitle,
    url,
    expiresAt: new Date(Date.now() + urlLifetime * 1000).toISOString(),
    contentType,
    contentLength: typeof asset.size_bytes === "number" ? asset.size_bytes : undefined,
    durationSeconds: typeof movie.duration_seconds === "number" ? movie.duration_seconds : undefined,
    source: accessSource,
  });
});
