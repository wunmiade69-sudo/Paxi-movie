import { createAdminClient } from "../_shared/admin.ts";
import { getVerifiedUserId } from "../_shared/auth.ts";
import { json, optionsResponse } from "../_shared/http.ts";
import { signPreviewUrl } from "../_shared/storage.ts";

const SIGNED_ARTWORK_SECONDS = 6 * 60 * 60;
const MAX_ARTWORK_BYTES = 20 * 1024 * 1024;
const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const ALLOWED_IMAGE_MIME_TYPES = new Set([
  "image/jpeg",
  "image/png",
  "image/webp",
  "image/avif",
  "image/gif",
]);

type ArtworkAsset = {
  id: string;
  media_type: string;
  storage_provider: string;
  storage_key: string;
  mime_type: string | null;
  size_bytes: number | string | null;
  status: string;
  is_private: boolean;
};

function safeHttpsUrl(value: unknown): string | null {
  if (typeof value !== "string" || !value.trim()) return null;
  try {
    const parsed = new URL(value.trim());
    return parsed.protocol === "https:" ? parsed.toString() : null;
  } catch {
    return null;
  }
}

function isReadyImage(asset: ArtworkAsset, expectedType: "poster" | "backdrop"): boolean {
  const size = Number(asset.size_bytes ?? 0);
  return asset.status === "ready" &&
    asset.media_type === expectedType &&
    typeof asset.storage_key === "string" &&
    asset.storage_key.trim().length > 0 &&
    (asset.storage_provider === "r2" || asset.storage_provider === "supabase") &&
    typeof asset.mime_type === "string" &&
    ALLOWED_IMAGE_MIME_TYPES.has(asset.mime_type.toLowerCase()) &&
    Number.isFinite(size) &&
    size > 0 &&
    size <= MAX_ARTWORK_BYTES;
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return optionsResponse();
  if (request.method !== "POST") return json({ error: "Method not allowed." }, 405);

  const admin = createAdminClient();
  if (!admin) return json({ error: "PAXI artwork service is not configured." }, 503);

  const userId = await getVerifiedUserId(request, admin);
  if (!userId) return json({ error: "Sign in to view PAXI artwork." }, 401);

  try {
    const contentLength = Number(request.headers.get("Content-Length") ?? 0);
    if (Number.isFinite(contentLength) && contentLength > 12 * 1024) {
      return json({ error: "Artwork request is too large." }, 413);
    }

    let body: unknown;
    try {
      body = await request.json();
    } catch {
      return json({ error: "Send a valid list of movie IDs." }, 400);
    }

    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return json({ error: "Send a valid list of movie IDs." }, 400);
    }

    const rawIds = (body as Record<string, unknown>).movieIds;
    if (!Array.isArray(rawIds) || rawIds.length < 1 || rawIds.length > 50) {
      return json({ error: "Request between 1 and 50 movie IDs." }, 400);
    }

    const movieIds = [...new Set(rawIds)];
    if (movieIds.some((id) => typeof id !== "string" || !UUID_PATTERN.test(id))) {
      return json({ error: "One or more movie IDs are invalid." }, 400);
    }

    const { data: movies, error: movieError } = await admin
      .from("movies")
      .select("id,poster_url,backdrop_url,poster_asset_id,backdrop_asset_id")
      .in("id", movieIds as string[])
      .eq("is_published", true)
      .eq("status", "published");

    if (movieError) {
      console.error("[PAXI_ARTWORK_MOVIES_ERROR]", movieError.message);
      return json({ error: "Published movie artwork could not be loaded." }, 503);
    }

    const publishedMovies = movies ?? [];
    const assetIds = [...new Set(
      publishedMovies.flatMap((movie) => [
        movie.poster_asset_id,
        movie.backdrop_asset_id,
      ]).filter((id): id is string => typeof id === "string" && UUID_PATTERN.test(id)),
    )];

    const assetsById = new Map<string, ArtworkAsset>();
    if (assetIds.length > 0) {
      const { data: assets, error: assetError } = await admin
        .from("media_assets")
        .select("id,media_type,storage_provider,storage_key,mime_type,size_bytes,status,is_private")
        .in("id", assetIds)
        .eq("status", "ready");

      if (assetError) {
        console.error("[PAXI_ARTWORK_ASSETS_ERROR]", assetError.message);
      } else {
        for (const asset of assets ?? []) {
          assetsById.set(asset.id, asset as ArtworkAsset);
        }
      }
    }

    const signedUrls = new Map<string, string>();
    const assetsToSign = new Map<string, ArtworkAsset>();

    for (const movie of publishedMovies) {
      const poster = typeof movie.poster_asset_id === "string"
        ? assetsById.get(movie.poster_asset_id)
        : undefined;
      const backdrop = typeof movie.backdrop_asset_id === "string"
        ? assetsById.get(movie.backdrop_asset_id)
        : undefined;

      if (poster && isReadyImage(poster, "poster")) {
        assetsToSign.set(poster.id, poster);
      }
      if (backdrop && isReadyImage(backdrop, "backdrop")) {
        assetsToSign.set(backdrop.id, backdrop);
      }
    }

    await Promise.all([...assetsToSign.values()].map(async (asset) => {
      try {
        const signed = await signPreviewUrl(asset, SIGNED_ARTWORK_SECONDS);
        const url = safeHttpsUrl(signed);
        if (url) signedUrls.set(asset.id, url);
      } catch (error) {
        console.error(
          "[PAXI_ARTWORK_SIGN_ERROR]",
          asset.id,
          error instanceof Error ? error.message : "Unknown signing error",
        );
      }
    }));

    const data = publishedMovies.map((movie) => {
      const posterAssetId = typeof movie.poster_asset_id === "string"
        ? movie.poster_asset_id
        : null;
      const backdropAssetId = typeof movie.backdrop_asset_id === "string"
        ? movie.backdrop_asset_id
        : null;

      return {
        movieId: movie.id,
        posterUrl: (posterAssetId ? signedUrls.get(posterAssetId) : null) ??
          safeHttpsUrl(movie.poster_url),
        backdropUrl: (backdropAssetId ? signedUrls.get(backdropAssetId) : null) ??
          safeHttpsUrl(movie.backdrop_url),
      };
    });

    return json({ data });
  } catch (error) {
    console.error(
      "[PAXI_ARTWORK_RESOLVER_ERROR]",
      error instanceof Error ? error.message : "Unknown error",
    );
    return json({ error: "PAXI artwork could not be resolved. Try again later." }, 500);
  }
});
