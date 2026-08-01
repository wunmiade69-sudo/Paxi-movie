import React, { useEffect, useState, useCallback } from "react";
import { View, Text, FlatList, StyleSheet, RefreshControl } from "react-native";
import { useNavigation, useRoute } from "@react-navigation/native";
import { scanFolder } from "@/services/library";
import { useLibraryStore } from "@/store/libraryStore";
import { usePlayerStore } from "@/store/playerStore";
import { useThumbnails } from "@/hooks/useThumbnails";
import { VideoItem } from "@/types";
import { colors, typography, spacing } from "@/theme";
import PosterTile from "@/components/ui/PosterTile";
import EmptyState from "@/components/ui/EmptyState";

function formatDuration(sec: number): string {
  const total = Math.round(sec);
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${m}:${String(s).padStart(2, "0")}`;
}

export default function FolderVideosScreen() {
  const navigation = useNavigation<any>();
  const route = useRoute<any>();
  const { albumId, title } = route.params as { albumId: string; title: string };

  const { isPrivate } = useLibraryStore();
  const setQueue = usePlayerStore((s) => s.setQueue);
  const { thumbs, load } = useThumbnails();

  const [videos, setVideos] = useState<VideoItem[]>([]);
  const [loading, setLoading] = useState(false);

  const refresh = useCallback(async () => {
    setLoading(true);
    const items = await scanFolder(albumId);
    setVideos(items.filter((v) => !isPrivate(v.id)));
    setLoading(false);
  }, [albumId]);

  useEffect(() => {
    refresh();
  }, [refresh]);

  const play = (item: VideoItem) => {
    const index = videos.findIndex((v) => v.id === item.id);
    setQueue(videos, index);
    navigation.navigate("Player");
  };

  return (
    <View style={styles.container}>
      <View style={styles.header}>
        <Text style={styles.title}>{title}</Text>
      </View>
      <FlatList
        data={videos}
        keyExtractor={(item) => item.id}
        numColumns={3}
        columnWrapperStyle={{ paddingHorizontal: spacing.lg, gap: spacing.md }}
        contentContainerStyle={{ paddingTop: spacing.sm, paddingBottom: spacing.xxl, gap: spacing.lg }}
        refreshControl={<RefreshControl refreshing={loading} onRefresh={refresh} tintColor={colors.gold} />}
        ListEmptyComponent={!loading ? <EmptyState title="No videos in this folder" /> : null}
        renderItem={({ item }) => {
          load(item);
          return (
            <PosterTile
              title={item.filename}
              subtitle={formatDuration(item.durationSec)}
              imageUri={thumbs[item.id]}
              orientation="portrait"
              onPress={() => play(item)}
            />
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
});
