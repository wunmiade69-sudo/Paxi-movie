import * as MediaLibrary from "expo-media-library";
import * as VideoThumbnails from "expo-video-thumbnails";
import { VideoItem } from "@/types";

/**
 * Scans the device for videos (all folders MediaLibrary can see: Camera,
 * Downloads, WhatsApp, etc.) - this is the "automatic video library"
 * feature. Call scanLibrary() on app start and on pull-to-refresh.
 */
export async function requestLibraryPermission(): Promise<boolean> {
  const { status } = await MediaLibrary.requestPermissionsAsync();
  return status === "granted";
}

export async function scanLibrary(): Promise<VideoItem[]> {
  const granted = await requestLibraryPermission();
  if (!granted) return [];

  const items: VideoItem[] = [];
  let after: MediaLibrary.AssetRef | undefined;
  // Page through in batches of 100 so a large library doesn't block the UI thread.
  while (true) {
    const page = await MediaLibrary.getAssetsAsync({
      mediaType: "video",
      first: 100,
      after,
      sortBy: [[MediaLibrary.SortBy.creationTime, false]],
    });
    for (const asset of page.assets) {
      items.push({
        id: asset.id,
        uri: asset.uri,
        filename: asset.filename,
        durationSec: asset.duration,
        addedAt: asset.creationTime,
        source: "library",
      });
    }
    if (!page.hasNextPage) break;
    after = page.endCursor;
  }
  return items;
}

/**
 * Real folder browsing, backed by MediaLibrary albums (which map to actual
 * device folders — Camera, Downloads, WhatsApp Video, etc. — on Android;
 * "Albums" on iOS). This replaces the placeholder "Folders" gap from the
 * category chips: it now shows the device's real folder structure instead
 * of falling through to "All".
 */
export interface FolderSummary {
  id: string;
  title: string;
  videoCount: number;
}

export async function getFolders(): Promise<FolderSummary[]> {
  const granted = await requestLibraryPermission();
  if (!granted) return [];

  const albums = await MediaLibrary.getAlbumsAsync({ includeSmartAlbums: true });
  const folders: FolderSummary[] = [];
  for (const album of albums) {
    // assetCount on an album isn't filtered by mediaType, so check for at
    // least one video before listing it as a "video folder".
    const page = await MediaLibrary.getAssetsAsync({ album, mediaType: "video", first: 1 });
    if (page.totalCount > 0) {
      folders.push({ id: album.id, title: album.title, videoCount: page.totalCount });
    }
  }
  return folders;
}

export async function scanFolder(albumId: string): Promise<VideoItem[]> {
  const items: VideoItem[] = [];
  let after: MediaLibrary.AssetRef | undefined;
  while (true) {
    const page = await MediaLibrary.getAssetsAsync({
      album: albumId,
      mediaType: "video",
      first: 100,
      after,
      sortBy: [[MediaLibrary.SortBy.creationTime, false]],
    });
    for (const asset of page.assets) {
      items.push({
        id: asset.id,
        uri: asset.uri,
        filename: asset.filename,
        durationSec: asset.duration,
        addedAt: asset.creationTime,
        source: "library",
      });
    }
    if (!page.hasNextPage) break;
    after = page.endCursor;
  }
  return items;
}

/**
 * Permanently deletes videos from the device (via the system's delete
 * confirmation on iOS, or directly on Android with MediaLibrary write
 * permission). This is real and irreversible - callers must confirm with
 * the user first, this function doesn't ask twice.
 */
export async function deleteVideos(ids: string[]): Promise<boolean> {
  try {
    return await MediaLibrary.deleteAssetsAsync(ids);
  } catch {
    return false;
  }
}

/** Generates (and caches nothing itself - caller should cache) a thumbnail for a video. */
export async function getThumbnail(videoUri: string, atSec = 1): Promise<string | undefined> {
  try {
    const { uri } = await VideoThumbnails.getThumbnailAsync(videoUri, { time: atSec * 1000 });
    return uri;
  } catch {
    return undefined;
  }
}
