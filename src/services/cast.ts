/**
 * Chromecast support via react-native-google-cast. This is a native module,
 * so it only works in a dev-client / EAS build - NOT in vanilla Expo Go.
 * After `npx expo prebuild`, the cast button will appear automatically
 * (react-native-google-cast auto-adds the system cast button UI).
 *
 * DLNA (casting to non-Chromecast smart TVs / DLNA renderers) has no actively
 * maintained React Native library as of writing. The realistic paths if you
 * need it later:
 *   1. Write a small native Android module using an SSDP/DLNA Java library
 *      (e.g. Cling) and bridge it to JS - a few days of native Android work.
 *   2. Ship Chromecast first (covers most "casting" demand), add DLNA as a
 *      v2.1 feature once you've got real user demand data for it.
 * This file only implements Chromecast for that reason.
 */
import { VideoItem } from "@/types";

let GoogleCast: typeof import("react-native-google-cast") | null = null;
try {
  GoogleCast = require("react-native-google-cast");
} catch {
  GoogleCast = null;
}

export function isCastAvailable(): boolean {
  return GoogleCast !== null;
}

export async function castVideo(video: VideoItem, positionSec = 0): Promise<void> {
  if (!GoogleCast) {
    throw new Error("Cast module not built into this binary yet - run `npx expo prebuild` and rebuild.");
  }
  const client = GoogleCast.CastContext.getSessionManager();
  const session = await client.getCurrentCastSession();
  if (!session) {
    throw new Error("No Chromecast connected - tap the cast icon to pick one first.");
  }
  await session.loadMedia({
    mediaInfo: {
      contentUrl: video.uri,
      contentType: "video/mp4",
      metadata: { type: "movie", title: video.filename },
    },
    startTime: positionSec,
  });
}
