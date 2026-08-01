import { useCallback, useState } from "react";
import { getThumbnail } from "@/services/library";
import { VideoItem } from "@/types";

/**
 * Lazy thumbnail cache shared by any screen rendering VideoItem tiles.
 * Call `load(item)` when a tile is about to render (e.g. FlatList
 * renderItem or onViewableItemsChanged) — it's a no-op if already cached
 * or already in flight.
 */
export function useThumbnails() {
  const [thumbs, setThumbs] = useState<Record<string, string>>({});
  const [pending, setPending] = useState<Set<string>>(new Set());

  const load = useCallback(
    async (item: VideoItem) => {
      if (thumbs[item.id] || pending.has(item.id)) return;
      setPending((p) => new Set(p).add(item.id));
      const uri = await getThumbnail(item.uri);
      if (uri) setThumbs((t) => ({ ...t, [item.id]: uri }));
      setPending((p) => {
        const next = new Set(p);
        next.delete(item.id);
        return next;
      });
    },
    [thumbs, pending]
  );

  return { thumbs, load };
}
