import React, { useEffect, useMemo, useState, useCallback } from "react";
import { View, Text, TextInput, FlatList, StyleSheet, RefreshControl, Pressable, Alert } from "react-native";
import { useNavigation, useRoute } from "@react-navigation/native";
import { Ionicons } from "@expo/vector-icons";
import * as Sharing from "expo-sharing";
import { scanLibrary, deleteVideos } from "@/services/library";
import { categorize, Category, CATEGORY_LABELS } from "@/services/categorize";
import { useLibraryStore } from "@/store/libraryStore";
import { usePlayerStore } from "@/store/playerStore";
import { useThumbnails } from "@/hooks/useThumbnails";
import { VideoItem } from "@/types";
import { colors, typography, spacing } from "@/theme";
import PosterTile from "@/components/ui/PosterTile";
import Chip from "@/components/ui/Chip";
import IconButton from "@/components/ui/IconButton";
import EmptyState from "@/components/ui/EmptyState";
import AddToPlaylistSheet from "@/components/AddToPlaylistSheet";

// Category chips are separate from folder browsing (Folders link above) —
// categories are heuristic content-type buckets, folders are the device's
// real directory structure via MediaLibrary albums.
const FILTERS: Array<{ key: Category | "all"; label: string }> = [
  { key: "all", label: "All" },
  { key: "movies", label: CATEGORY_LABELS.movies },
  { key: "tv", label: CATEGORY_LABELS.tv },
  { key: "anime", label: CATEGORY_LABELS.anime },
  { key: "home", label: CATEGORY_LABELS.home },
];

function formatDuration(sec: number): string {
  const total = Math.round(sec);
  const h = Math.floor(total / 3600);
  const m = Math.floor((total % 3600) / 60);
  const s = total % 60;
  return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${String(s).padStart(2, "0")}` : `${m}:${String(s).padStart(2, "0")}`;
}

const SORTS = [
  { key: "date", label: "Newest" },
  { key: "name", label: "Name A-Z" },
  { key: "duration", label: "Longest" },
] as const;
type SortKey = (typeof SORTS)[number]["key"];

function sortVideos(list: VideoItem[], sort: SortKey): VideoItem[] {
  const copy = [...list];
  if (sort === "name") return copy.sort((a, b) => a.filename.localeCompare(b.filename));
  if (sort === "duration") return copy.sort((a, b) => b.durationSec - a.durationSec);
  return copy.sort((a, b) => b.addedAt - a.addedAt);
}

export default function LibraryScreen() {
  const navigation = useNavigation<any>();
  const route = useRoute<any>();
  const initialCategory: Category | "all" =
    route.params?.category && FILTERS.some((f) => f.key === route.params.category) ? route.params.category : "all";

  const {
    videos,
    setVideos,
    loading,
    setLoading,
    toggleFavorite,
    isFavorite,
    addToPrivate,
    isPrivate,
    togglePinned,
    isPinned,
    pinnedIds,
    hydrate,
  } = useLibraryStore();
  const setQueue = usePlayerStore((s) => s.setQueue);
  const { thumbs, load } = useThumbnails();

  const [query, setQuery] = useState("");
  const [activeCategory, setActiveCategory] = useState<Category | "all">(initialCategory);
  const [sort, setSort] = useState<SortKey>("date");
  const [selectionMode, setSelectionMode] = useState(false);
  const [selectedIds, setSelectedIds] = useState<Set<string>>(new Set());
  const [playlistSheetVisible, setPlaylistSheetVisible] = useState(false);

  const favorites = useLibraryStore((s) => s.favorites);

  const exitSelection = () => {
    setSelectionMode(false);
    setSelectedIds(new Set());
  };

  const toggleSelected = (id: string) => {
    setSelectedIds((prev) => {
      const next = new Set(prev);
      next.has(id) ? next.delete(id) : next.add(id);
      if (next.size === 0) setSelectionMode(false);
      return next;
    });
  };

  const startSelection = (id: string) => {
    setSelectionMode(true);
    setSelectedIds(new Set([id]));
  };

  const selectedArray = [...selectedIds];

  const bulkFavorite = () => {
    const allAlreadyFav = selectedArray.every((id) => favorites.has(id));
    selectedArray.forEach((id) => {
      if (allAlreadyFav) {
        if (favorites.has(id)) toggleFavorite(id);
      } else {
        if (!favorites.has(id)) toggleFavorite(id);
      }
    });
  };

  const bulkPin = () => {
    const allAlreadyPinned = selectedArray.every((id) => pinnedIds.has(id));
    selectedArray.forEach((id) => {
      if (allAlreadyPinned) {
        if (pinnedIds.has(id)) togglePinned(id);
      } else {
        if (!pinnedIds.has(id)) togglePinned(id);
      }
    });
  };

  const bulkPrivate = () => {
    selectedArray.forEach((id) => addToPrivate(id));
    exitSelection();
  };

  const bulkShare = async () => {
    if (selectedArray.length > 1) {
      Alert.alert(
        "One at a time",
        "Sharing multiple files isn't reliably supported across devices yet — select one video to share."
      );
      return;
    }
    const video = videos.find((v) => v.id === selectedArray[0]);
    if (!video) return;
    const available = await Sharing.isAvailableAsync();
    if (!available) {
      Alert.alert("Sharing not available", "This device doesn't support sharing.");
      return;
    }
    await Sharing.shareAsync(video.uri);
  };

  const bulkDelete = () => {
    Alert.alert(
      `Delete ${selectedArray.length} video${selectedArray.length === 1 ? "" : "s"}?`,
      "This permanently removes the file(s) from your device. This can't be undone.",
      [
        { text: "Cancel", style: "cancel" },
        {
          text: "Delete",
          style: "destructive",
          onPress: async () => {
            const ok = await deleteVideos(selectedArray);
            if (ok) {
              setVideos(videos.filter((v) => !selectedIds.has(v.id)));
              exitSelection();
            } else {
              Alert.alert("Delete failed", "Couldn't delete one or more files — check storage permissions.");
            }
          },
        },
      ]
    );
  };

  const refresh = useCallback(async () => {
    setLoading(true);
    const items = await scanLibrary();
    setVideos(items);
    setLoading(false);
  }, []);

  useEffect(() => {
    hydrate();
    refresh();
  }, []);

  const visibleVideos = useMemo(() => {
    let list = videos.filter((v) => !isPrivate(v.id));
    if (activeCategory !== "all") {
      list = list.filter((v) => categorize(v) === activeCategory);
    }
    if (query.trim()) {
      const q = query.trim().toLowerCase();
      list = list.filter((v) => v.filename.toLowerCase().includes(q));
    }
    const sorted = sortVideos(list, sort);
    // Pinned items float to the top, keeping the chosen sort within each group.
    return [...sorted.filter((v) => isPinned(v.id)), ...sorted.filter((v) => !isPinned(v.id))];
  }, [videos, activeCategory, query, sort, pinnedIds]);

  const play = (item: VideoItem) => {
    const index = visibleVideos.findIndex((v) => v.id === item.id);
    setQueue(visibleVideos, index);
    navigation.navigate("Player");
  };

  return (
    <View style={styles.container}>
      <View style={styles.header}>
        {selectionMode ? (
          <>
            <Pressable onPress={exitSelection} hitSlop={8}>
              <Ionicons name="close" size={22} color={colors.textPrimary} />
            </Pressable>
            <Text style={styles.title}>{selectedIds.size} selected</Text>
            <Pressable onPress={() => setSelectedIds(new Set(visibleVideos.map((v) => v.id)))} hitSlop={8}>
              <Text style={styles.foldersLinkText}>Select all</Text>
            </Pressable>
          </>
        ) : (
          <>
            <Text style={styles.title}>Library</Text>
            <Pressable style={styles.foldersLink} onPress={() => navigation.navigate("Folders")} hitSlop={8}>
              <Ionicons name="folder-outline" size={16} color={colors.gold} />
              <Text style={styles.foldersLinkText}>Folders</Text>
            </Pressable>
          </>
        )}
      </View>

      {selectionMode && (
        <View style={styles.actionBar}>
          <ActionBtn icon="heart-outline" label="Favorite" onPress={bulkFavorite} />
          <ActionBtn icon="pin-outline" label="Pin" onPress={bulkPin} />
          <ActionBtn icon="list-outline" label="Playlist" onPress={() => setPlaylistSheetVisible(true)} />
          <ActionBtn icon="lock-closed-outline" label="Private" onPress={bulkPrivate} />
          <ActionBtn icon="share-outline" label="Share" onPress={bulkShare} />
          <ActionBtn icon="trash-outline" label="Delete" onPress={bulkDelete} danger />
        </View>
      )}

      <View style={styles.searchRow}>
        <Ionicons name="search" size={18} color={colors.textSecondary} />
        <TextInput
          value={query}
          onChangeText={setQuery}
          placeholder="Search your library"
          placeholderTextColor={colors.textTertiary}
          style={styles.searchInput}
        />
        {query.length > 0 && (
          <Pressable onPress={() => setQuery("")} hitSlop={8}>
            <Ionicons name="close-circle" size={18} color={colors.textTertiary} />
          </Pressable>
        )}
      </View>

      <FlatList
        horizontal
        showsHorizontalScrollIndicator={false}
        data={FILTERS}
        keyExtractor={(f) => f.key}
        contentContainerStyle={styles.filterRow}
        renderItem={({ item }) => (
          <Chip label={item.label} selected={activeCategory === item.key} onPress={() => setActiveCategory(item.key)} />
        )}
      />

      <FlatList
        horizontal
        showsHorizontalScrollIndicator={false}
        data={SORTS}
        keyExtractor={(s) => s.key}
        contentContainerStyle={[styles.filterRow, { paddingTop: 0 }]}
        renderItem={({ item }) => (
          <Chip label={item.label} selected={sort === item.key} onPress={() => setSort(item.key)} />
        )}
      />

      <FlatList
        data={visibleVideos}
        keyExtractor={(item) => item.id}
        numColumns={3}
        columnWrapperStyle={{ paddingHorizontal: spacing.lg, gap: spacing.md }}
        contentContainerStyle={{ paddingTop: spacing.sm, paddingBottom: spacing.xxl, gap: spacing.lg }}
        refreshControl={<RefreshControl refreshing={loading} onRefresh={refresh} tintColor={colors.gold} />}
        ListEmptyComponent={
          !loading ? (
            <EmptyState
              title={query || activeCategory !== "all" ? "No matches" : "No videos found yet"}
              message={
                query || activeCategory !== "all"
                  ? "Try a different search term or category."
                  : "Pull down to refresh, or check the app has storage/media permission."
              }
            />
          ) : null
        }
        renderItem={({ item }) => {
          load(item);
          return (
            <View>
              <PosterTile
                title={item.filename}
                subtitle={formatDuration(item.durationSec)}
                imageUri={thumbs[item.id]}
                orientation="portrait"
                selected={selectionMode && selectedIds.has(item.id)}
                onPress={() => (selectionMode ? toggleSelected(item.id) : play(item))}
                onLongPress={() => (selectionMode ? toggleSelected(item.id) : startSelection(item.id))}
              />
              {!selectionMode && (
                <>
                  <IconButton size={28} variant="filled" style={styles.favButton} onPress={() => toggleFavorite(item.id)}>
                    <Ionicons
                      name={isFavorite(item.id) ? "heart" : "heart-outline"}
                      size={15}
                      color={isFavorite(item.id) ? colors.gold : colors.white}
                    />
                  </IconButton>
                  <IconButton size={28} variant="filled" style={styles.privateButton} onPress={() => addToPrivate(item.id)}>
                    <Ionicons name="lock-closed-outline" size={14} color={colors.white} />
                  </IconButton>
                  <IconButton size={28} variant="filled" style={styles.pinButton} onPress={() => togglePinned(item.id)}>
                    <Ionicons
                      name={isPinned(item.id) ? "pin" : "pin-outline"}
                      size={14}
                      color={isPinned(item.id) ? colors.gold : colors.white}
                    />
                  </IconButton>
                </>
              )}
            </View>
          );
        }}
      />

      <AddToPlaylistSheet
        visible={playlistSheetVisible}
        onClose={() => setPlaylistSheetVisible(false)}
        videoIds={selectedArray}
        onAdded={exitSelection}
      />
    </View>
  );
}

function ActionBtn({ icon, label, onPress, danger }: { icon: any; label: string; onPress: () => void; danger?: boolean }) {
  return (
    <Pressable style={styles.actionBtn} onPress={onPress}>
      <Ionicons name={icon} size={20} color={danger ? colors.error : colors.gold} />
      <Text style={[styles.actionBtnLabel, danger && { color: colors.error }]}>{label}</Text>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.background },
  header: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    paddingHorizontal: spacing.lg,
    paddingTop: spacing.lg,
  },
  title: { ...typography.h1, color: colors.textPrimary },
  foldersLink: { flexDirection: "row", alignItems: "center", gap: spacing.xs },
  foldersLinkText: { ...typography.captionStrong, color: colors.gold },
  searchRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: spacing.sm,
    backgroundColor: colors.card,
    borderRadius: 999,
    borderWidth: 1,
    borderColor: colors.border,
    marginHorizontal: spacing.lg,
    marginTop: spacing.md,
    paddingHorizontal: spacing.md,
    height: 42,
  },
  searchInput: { flex: 1, color: colors.textPrimary, ...typography.body },
  filterRow: { paddingHorizontal: spacing.lg, gap: spacing.sm, paddingVertical: spacing.md },
  favButton: { position: "absolute", top: spacing.xs, right: spacing.xs },
  privateButton: { position: "absolute", top: spacing.xs + 32, right: spacing.xs },
  pinButton: { position: "absolute", top: spacing.xs + 64, right: spacing.xs },
  actionBar: {
    flexDirection: "row",
    justifyContent: "space-around",
    paddingVertical: spacing.sm,
    marginHorizontal: spacing.lg,
    marginTop: spacing.sm,
    backgroundColor: colors.card,
    borderRadius: 12,
    borderWidth: 1,
    borderColor: colors.border,
  },
  actionBtn: { alignItems: "center", gap: 2, paddingHorizontal: spacing.xs },
  actionBtnLabel: { ...typography.micro, color: colors.textSecondary },
});
