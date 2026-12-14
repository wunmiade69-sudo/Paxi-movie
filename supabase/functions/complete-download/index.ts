import { getVerifiedUserId } from "../_shared/auth.ts";
import { createAdminClient } from "../_shared/admin.ts";
import { json, optionsResponse } from "../_shared/http.ts";

function isUuid(value: unknown): value is string {
  return typeof value === "string" &&
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return optionsResponse();
  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const db = createAdminClient();
  if (!db) return json({ error: "Download completion is not configured" }, 503);

  const userId = await getVerifiedUserId(request, db);
  if (!userId) return json({ error: "A valid authenticated session is required" }, 401);

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return json({ error: "Invalid request body" }, 400);
  }

  const record = body as Record<string, unknown> | null;
  const requestId = typeof record?.requestId === "string" ? record.requestId.trim() : "";
  const status = record?.status === "completed" ? "completed" :
    record?.status === "failed" ? "failed" : "";

  if (!isUuid(requestId) || !status) {
    return json({ error: "A valid requestId and terminal status are required" }, 400);
  }

  const failureReason = typeof record?.failureReason === "string"
    ? record.failureReason.trim().slice(0, 500)
    : null;

  const { data, error } = await db.rpc("finalize_movie_download", {
    p_user_id: userId,
    p_request_id: requestId,
    p_status: status,
    p_failure_reason: failureReason,
  });

  if (error) {
    console.error("[PAXI_DOWNLOAD_FINALIZE_ERROR]", error.message);
    return json({ error: "Download record could not be finalized" }, 500);
  }

  const result = data as Record<string, unknown> | null;
  if (result?.ok !== true) {
    const code = typeof result?.code === "string" ? result.code : "DOWNLOAD_FINALIZE_FAILED";
    const statusCode = code === "REQUEST_EXPIRED" || code === "PURCHASE_ALREADY_USED"
      ? 409
      : code === "PROFILE_NOT_FOUND"
      ? 404
      : 400;
    return json({
      error: typeof result?.error === "string" ? result.error : "Download could not be finalized",
      code,
    }, statusCode);
  }

  return json({
    ok: true,
    status: result.status ?? status,
    alreadyFinalized: result.alreadyFinalized === true,
    source: result.source,
    movieId: result.movieId,
  });
});
