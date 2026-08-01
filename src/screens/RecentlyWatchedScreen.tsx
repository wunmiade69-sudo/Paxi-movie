import React, { useMemo } from "react";
import { View, Text, FlatList, StyleSheet, Alert, Pressable } from "react-native";
import { useNavigation } from "@react-navigation/native";
import { useLibraryStore } from "@/store/libraryStore";
import { usePlayerStore } from "@/store/playerStore";
import { useProgressStore } from "@/store/progressStore";
import { useThumbnails } from "@/hooks/useThumbnails";
import { VideoItem } from "@/types";
import { colors, typography, spacing } from "@/theme";
import ProgressVideoRow from "@/components/ProgressVideoRow";
import EmptyState from "@/components/ui/EmptyState";

export default function RecentlyWatchedScreen() {
  const navigation = useNavigation<any>();
  const videos = useLibraryStore((s) => s.videos);
  const isPrivate = useLibraryStore((s) => s.isPrivate);
  const setQueue = usePlayerStore((s) => s.setQueue);
  const history = useProgressStore((s) => s.history);
  const clearAll = useProgressStore((s) => s.clearAll);

  const { thumbs, load } = useThumbnails();

  const byId = useMemo(() => {
    const map: Record<string, VideoItem> = {};
    for (const v of videos) map[v.id] = v;
    return map;
  }, [videos]);

  const entries = history()
    .map((entry) => ({ entry, video: byId[entry.id] }))
    .filter((x) => !!x.video && !isPrivate(x.video.id));

  const play = (video: VideoItem) => {
    setQueue(videos, videos.findIndex((v) => v.id === video.id));
    navigation.navigate("Player");
  };

  const confirmClear = () => {
    Alert.alert("Clear watch history?", "This removes all Continue Watching and Recently Watched data. This can't be undone.", [
      { text: "Cancel", style: "cancel" },
      { text: "Clear", style: "destructive", onPress: clearAll },
    ]);
  };

  return (
    <View style={styles.container}>
      <View style={styles.header}>
        <Text style={styles.title}>Recently Watched</Text>
        {entries.length > 0 && (
          <Pressable onPress={confirmClear} hitSlop={8}>
            <Text style={styles.clearLink}>Clear</Text>
          </Pressable>
        )}
      </View>
      <FlatList
        data={entries}
        keyExtractor={(x) => x.video.id}
        contentContainerStyle={{ paddingVertical: spacing.sm }}
        ListEmptyComponent={
          <EmptyState icon="🕒" title="No watch history yet" message="Videos you watch will show up here, most recent first." />
        }
        renderItem={({ item }) => {
          load(item.video);
          const finished = item.entry.durationSec > 0 && item.entry.positionSec / item.entry.durationSec >= 0.95;
          return (
            <ProgressVideoRow
              title={item.video.filename}
              imageUri={thumbs[item.video.id]}
              positionSec={item.entry.positionSec}
              durationSec={item.entry.durationSec}
              updatedAt={item.entry.updatedAt}
              totalWatchedSec={item.entry.totalWatchedSec}
              finished={finished}
              onPress={() => play(item.video)}
            />
          );
        }}
      />
    </View>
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
  clearLink: { ...typography.captionStrong, color: colors.gold },
});
