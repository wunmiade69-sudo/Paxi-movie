import type { SupabaseClient } from "@supabase/supabase-js";

function getUserClaims(request: Request): Record<string, unknown> | null {
  const authorization = request.headers.get("Authorization");
  const match = authorization?.match(/^Bearer\s+([^\s]+)$/i);
  if (!match) return null;
  try {
    const payloadSegment = match[1].split(".")[1];
    if (!payloadSegment) return null;
    const base64 = payloadSegment.replace(/-/g, "+").replace(/_/g, "/");
    const payload = JSON.parse(atob(base64.padEnd(Math.ceil(base64.length / 4) * 4, "=")));
    return payload && typeof payload === "object" ? payload as Record<string, unknown> : null;
  } catch { return null; }
}

// Legacy claim readers are retained for non-sensitive display-only uses.
// Never use them to authorize an operation.
export function getUserId(request: Request): string | null {
  const subject = getUserClaims(request)?.sub;
  return typeof subject === "string" && subject.length > 0 ? subject : null;
}
export function getUserEmail(request: Request): string | null {
  const email = getUserClaims(request)?.email;
  return typeof email === "string" && email.length > 0 ? email : null;
}

/** Validate the bearer token with Supabase Auth; decoding a JWT is not authentication. */
export async function getVerifiedUserId(
  request: Request,
  client: SupabaseClient,
): Promise<string | null> {
  const authorization = request.headers.get("Authorization");
  const match = authorization?.match(/^Bearer\s+([^\s]+)$/i);
  if (!match) return null;
  try {
    const { data, error } = await client.auth.getUser(match[1]);
    if (error || !data.user?.id) return null;
    return data.user.id;
  } catch {
    return null;
  }
}
