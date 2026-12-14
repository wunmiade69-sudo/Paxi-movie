import { AwsClient } from "aws4fetch";
import { createAdminClient } from "./admin.ts";
export type StorageAsset = { storage_provider: string; storage_key: string; };
const MAX_PRESIGNED_URL_SECONDS = 7 * 24 * 60 * 60;
function validateRequest(asset: StorageAsset, seconds: number) {
  if (!Number.isInteger(seconds) || seconds < 1 || seconds > MAX_PRESIGNED_URL_SECONDS) throw new Error("Signed URL lifetime must be between 1 second and 7 days.");
  if (!asset.storage_key) throw new Error("The media asset has no storage key.");
}
async function signR2GetUrl(asset: StorageAsset, seconds: number): Promise<string> {
  const accountId = Deno.env.get("R2_ACCOUNT_ID");
  const accessKeyId = Deno.env.get("R2_ACCESS_KEY_ID");
  const secretAccessKey = Deno.env.get("R2_SECRET_ACCESS_KEY");
  const bucket = Deno.env.get("R2_BUCKET");
  if (!accountId || !/^[a-f0-9]{32}$/i.test(accountId) || !accessKeyId || !secretAccessKey || !bucket) throw new Error("R2 signing is not configured.");
  const client = new AwsClient({ accessKeyId, secretAccessKey, service: "s3", region: "auto" });
  const endpoint = "https://" + accountId + ".r2.cloudflarestorage.com";
  const encodedKey = asset.storage_key.split("/").map(encodeURIComponent).join("/");
  const url = new URL(encodeURIComponent(bucket) + "/" + encodedKey, endpoint + "/");
  url.searchParams.set("X-Amz-Expires", String(seconds));
  const signed = await client.sign(new Request(url), { aws: { signQuery: true } });
  return signed.url.toString();
}
async function signStorageUrl(asset: StorageAsset, seconds: number): Promise<string> {
  validateRequest(asset, seconds);
  if (asset.storage_provider === "r2") return signR2GetUrl(asset, seconds);
  if (asset.storage_provider === "supabase") {
    const adminClient = createAdminClient();
    if (!adminClient) throw new Error("Supabase storage signing is not configured.");
    const { data, error } = await adminClient.storage.from("paxi-media").createSignedUrl(asset.storage_key, seconds);
    if (error || !data?.signedUrl) throw new Error("Supabase could not sign the media URL.");
    return data.signedUrl;
  }
  throw new Error("Unsupported media storage provider: " + asset.storage_provider);
}
export function signDownloadUrl(asset: StorageAsset, seconds: number): Promise<string> { return signStorageUrl(asset, seconds); }
export function signPreviewUrl(asset: StorageAsset, seconds: number): Promise<string> { return signStorageUrl(asset, seconds); }