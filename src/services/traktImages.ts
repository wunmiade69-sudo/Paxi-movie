import * as FileSystem from "expo-file-system";

/**
 * Trakt requires every image used by an app to be cached locally.
 * This service stores poster artwork in the app's cache directory and
 * returns only local file:// URIs to image components (never CDN hotlinks).
 */
const inFlight = new Map<string, Promise<string | undefined>>();

function hash(value: string): string {
  let result = 2166136261;
  for (let index = 0; index < value.length; index += 1) {
    result ^= value.charCodeAt(index);
    result = Math.imul(result, 16777619);
  }
  return (result >>> 0).toString(16);
}

function toImageUrl(value: string): string {
  return value.startsWith("https://") ? value : `https://${value.replace(/^\/+/, "")}`;
}

export async function cacheTraktImage(
  candidates?: string[] | null,
): Promise<string | undefined> {
  const candidate = candidates?.[0]?.trim();
  if (!candidate) return undefined;

  const sourceUrl = toImageUrl(candidate);
  const existing = inFlight.get(sourceUrl);
  if (existing) return existing;

  const task = (async () => {
    const baseDirectory = FileSystem.cacheDirectory ?? FileSystem.documentDirectory;
    if (!baseDirectory) return undefined;

    const directory = `${baseDirectory}trakt-images/`;
    const destination = `${directory}${hash(sourceUrl)}.webp`;

    try {
      await FileSystem.makeDirectoryAsync(directory, { intermediates: true });
      const current = await FileSystem.getInfoAsync(destination);
      if (current.exists) return destination;

      const downloaded = await FileSystem.downloadAsync(sourceUrl, destination);
      return downloaded.status === 200 ? downloaded.uri : undefined;
    } catch (error) {
      console.warn("PAXI could not cache Trakt artwork:", error);
      return undefined;
    }
  })();

  inFlight.set(sourceUrl, task);
  try {
    return await task;
  } finally {
    inFlight.delete(sourceUrl);
  }
}
