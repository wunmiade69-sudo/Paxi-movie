import React, { useEffect, useMemo } from "react";
import { View, Text, FlatList, StyleSheet } from "react-native";
import { useNavigation } from "@react-navigation/native";
import { useLibraryStore } from "@/store/libraryStore";
import { usePlayerStore } from "@/store/playerStore";
import { useProgressStore } from "@/store/progressStore";
import { useThumbnails } from "@/hooks/useThumbnails";
import { VideoItem } from "@/types";
import { colors, typography, spacing } from "@/theme";
import ProgressVideoRow from "@/components/ProgressVideoRow";
import EmptyState from "@/components/ui/EmptyState";

export default function ContinueWatchingScreen() {
  const navigation = useNavigation<any>();
  const videos = useLibraryStore((s) => s.videos);
  const isPrivate = useLibraryStore((s) => s.isPrivate);
  const setQueue = usePlayerStore((s) => s.setQueue);
  const continueWatching = useProgressStore((s) => s.continueWatching);
  const clearProgress = useProgressStore((s) => s.clearProgress);
  const { thumbs, load } = useThumbnails();

  const byId = useMemo(() => {
    const map: Record<string, VideoItem> = {};
    for (const v of videos) map[v.id] = v;
    return map;
  }, [videos]);

  const entries = continueWatching()
    .map((entry) => ({ entry, video: byId[entry.id] }))
    .filter((x) => !!x.video && !isPrivate(x.video.id));

  const play = (video: VideoItem) => {
    setQueue(videos, videos.findIndex((v) => v.id === video.id));
    navigation.navigate("Player");
  };

  return (
    <View style={styles.container}>
      <View style={styles.header}>
        <Text style={styles.title}>Continue Watching</Text>
      </View>
      <FlatList
        data={entries}
        keyExtractor={(x) => x.video.id}
        contentContainerStyle={{ paddingVertical: spacing.sm }}
        ListEmptyComponent={
          <EmptyState icon="🎬" title="You're all caught up!" message="Start watching a video and it will appear here." />
        }
        renderItem={({ item }) => {
          load(item.video);
          return (
            <ProgressVideoRow
              title={item.video.filename}
              imageUri={thumbs[item.video.id]}
              positionSec={item.entry.positionSec}
              durationSec={item.entry.durationSec}
              updatedAt={item.entry.updatedAt}
              onPress={() => play(item.video)}
              onRemove={() => clearProgress(item.video.id)}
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
