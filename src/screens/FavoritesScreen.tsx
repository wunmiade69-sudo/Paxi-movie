import React, { useEffect, useMemo, useState } from "react";
import { View, Text, FlatList, StyleSheet } from "react-native";
import { useNavigation } from "@react-navigation/native";
import { Ionicons } from "@expo/vector-icons";
import { useLibraryStore } from "@/store/libraryStore";
import { usePlayerStore } from "@/store/playerStore";
import { useProgressStore } from "@/store/progressStore";
import { useThumbnails } from "@/hooks/useThumbnails";
import { VideoItem } from "@/types";
import { colors, typography, spacing } from "@/theme";
import PosterTile from "@/components/ui/PosterTile";
import IconButton from "@/components/ui/IconButton";
import Chip from "@/components/ui/Chip";
import EmptyState from "@/components/ui/EmptyState";

function formatDuration(sec: number): string {
  const total = Math.round(sec);
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${m}:${String(s).padStart(2, "0")}`;
}

const SORTS = [
  { key: "newest", label: "Newest" },
  { key: "name", label: "Name A-Z" },
  { key: "played", label: "Recently Played" },
] as const;
type SortKey = (typeof SORTS)[number]["key"];

export default function FavoritesScreen() {
  const navigation = useNavigation<any>();
  const { videos, favorites, hydrate, toggleFavorite, isPrivate } = useLibraryStore();
  const setQueue = usePlayerStore((s) => s.setQueue);
  const progressById = useProgressStore((s) => s.byId);
  const { thumbs, load } = useThumbnails();

  const [sort, setSort] = useState<SortKey>("newest");

  useEffect(() => {
    hydrate();
  }, []);

  const favVideos = useMemo(() => {
    const list = videos.filter((v) => favorites.has(v.id) && !isPrivate(v.id));
    if (sort === "name") return [...list].sort((a, b) => a.filename.localeCompare(b.filename));
    if (sort === "played") {
      return [...list].sort((a, b) => (progressById[b.id]?.updatedAt ?? 0) - (progressById[a.id]?.updatedAt ?? 0));
    }
    return [...list].sort((a, b) => b.addedAt - a.addedAt);
  }, [videos, favorites, sort, progressById]);

  const play = (item: VideoItem) => {
    setQueue(favVideos, favVideos.findIndex((v) => v.id === item.id));
    navigation.navigate("Player");
  };

  return (
    <View style={styles.container}>
      <View style={styles.header}>
        <Text style={styles.title}>Favorites</Text>
      </View>

      <FlatList
        horizontal
        showsHorizontalScrollIndicator={false}
        data={SORTS}
        keyExtractor={(s) => s.key}
        contentContainerStyle={styles.sortRow}
        renderItem={({ item }) => <Chip label={item.label} selected={sort === item.key} onPress={() => setSort(item.key)} />}
      />

      <FlatList
        data={favVideos}
        keyExtractor={(item) => item.id}
        numColumns={3}
        columnWrapperStyle={{ paddingHorizontal: spacing.lg, gap: spacing.md }}
        contentContainerStyle={{ paddingTop: spacing.sm, paddingBottom: spacing.xxl, gap: spacing.lg }}
        ListEmptyComponent={
          <EmptyState icon="❤️" title="No favorites yet" message="Tap the heart on any video to save it here." />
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
                onPress={() => play(item)}
              />
              <IconButton size={28} variant="filled" style={styles.favButton} onPress={() => toggleFavorite(item.id)}>
                <Ionicons name="heart" size={15} color={colors.gold} />
              </IconButton>
            </View>
          );
        }}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.background },
  header: { paddingHorizontal: spacing.lg, paddingTop: spacing.lg },
  title: { ...typography.h1, color: colors.textPrimary },
  sortRow: { paddingHorizontal: spacing.lg, gap: spacing.sm, paddingVertical: spacing.md },
  favButton: { position: "absolute", top: spacing.xs, right: spacing.xs },
});
