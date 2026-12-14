import { getVerifiedUserId } from "../_shared/auth.ts";
import { createAdminClient } from "../_shared/admin.ts";
import { json, optionsResponse } from "../_shared/http.ts";
import { checkContentRights, limitSignedUrlLifetimeSeconds } from "../_shared/rights.ts";
import { signPreviewUrl } from "../_shared/storage.ts";

type PreviewAuthorizationRequest = { assetId: string; movieId?: string; episodeId?: string };

function isPreviewRequest(value: unknown): value is PreviewAuthorizationRequest {
  if (!value || typeof value !== "object") return false;
  const request = value as Record<string, unknown>;
  const hasMovie = typeof request.movieId === "string" && request.movieId.length > 0;
  const hasEpisode = typeof request.episodeId === "string" && request.episodeId.length > 0;
  return typeof request.assetId === "string" && request.assetId.length > 0 && hasMovie !== hasEpisode;
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return optionsResponse();
  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const adminClient = createAdminClient();
  if (!adminClient) return json({ error: "Preview authorization is not configured" }, 503);

  const userId = await getVerifiedUserId(request, adminClient);
  if (!userId) return json({ error: "A valid authenticated session is required to watch this preview" }, 401);

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json({ error: "Invalid request body" }, 400);
  }

  if (!isPreviewRequest(body)) {
    return json({ error: "Request exactly one movie or episode preview" }, 400);
  }

  const { data: asset, error: assetError } = await adminClient.from("media_assets")
    .select("id, media_type, storage_provider, storage_key, mime_type, size_bytes, status, is_private")
    .eq("id", body.assetId).eq("status", "ready").maybeSingle();

  if (assetError) return json({ error: "Preview lookup failed" }, 500);
  if (!asset || asset.media_type !== "trailer" || !asset.is_private) {
    return json({ error: "Preview asset is unavailable" }, 404);
  }

  const { data: profile, error: profileError } = await adminClient.from("profiles")
    .select("role").eq("user_id", userId).maybeSingle();
  if (profileError) return json({ error: "Account permissions could not be checked" }, 503);

  const isAdmin = profile?.role === "admin";
  let published = false;
  let episodeSeriesId: string | undefined;

  if (body.movieId) {
    const { data, error } = await adminClient.from("movies")
      .select("id,status,is_published").eq("id", body.movieId)
      .eq("preview_asset_id", body.assetId).maybeSingle();
    if (error) return json({ error: "Movie preview lookup failed" }, 500);
    published = Boolean(data && ((data.status === "published" && data.is_published === true) || isAdmin));
  } else if (body.episodeId) {
    const { data, error } = await adminClient.from("episodes")
      .select("id,series_id,status,is_published,series!inner(status, is_published)")
      .eq("id", body.episodeId).eq("preview_asset_id", body.assetId).maybeSingle();
    if (error) return json({ error: "Episode preview lookup failed" }, 500);

    episodeSeriesId = typeof data?.series_id === "string" ? data.series_id : undefined;
    const parentSeries = data?.series as { status?: string; is_published?: boolean } | null;
    published = Boolean(data && (
      (data.status === "published" && data.is_published === true &&
        parentSeries?.status === "published" && parentSeries?.is_published === true) ||
      isAdmin
    ));
  }

  if (!published) return json({ error: "Preview is not published" }, 404);

  const rights = body.movieId
    ? await checkContentRights(adminClient, request, {
      contentType: "movie",
      contentId: body.movieId,
      permission: "preview",
    })
    : await checkContentRights(adminClient, request, {
      contentType: "episode",
      contentId: body.episodeId!,
      seriesId: episodeSeriesId,
      permission: "preview",
    });

  if (!rights.allowed) {
    return json({ error: rights.message ?? "Preview access is not permitted", code: rights.code }, rights.status);
  }

  const urlLifetime = limitSignedUrlLifetimeSeconds(300, rights.validUntil);
  if (urlLifetime < 1) {
    return json({ error: "The distribution licence has ended", code: "RIGHTS_WINDOW_INACTIVE" }, 403);
  }

  let signedUrl: string;
  try {
    signedUrl = await signPreviewUrl(
      { storage_provider: asset.storage_provider, storage_key: asset.storage_key },
      urlLifetime,
    );
  } catch {
    return json({ error: "Preview authorization failed" }, 500);
  }

  return json({
    url: signedUrl,
    expiresAt: new Date(Date.now() + urlLifetime * 1000).toISOString(),
    contentType: asset.mime_type,
    contentLength: asset.size_bytes ?? undefined,
  });
});
