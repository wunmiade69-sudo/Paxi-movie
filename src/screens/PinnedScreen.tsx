import React from "react";
import { View, Text, FlatList, StyleSheet } from "react-native";
import { useNavigation } from "@react-navigation/native";
import { Ionicons } from "@expo/vector-icons";
import { useLibraryStore } from "@/store/libraryStore";
import { usePlayerStore } from "@/store/playerStore";
import { useThumbnails } from "@/hooks/useThumbnails";
import { VideoItem } from "@/types";
import { colors, typography, spacing } from "@/theme";
import PosterTile from "@/components/ui/PosterTile";
import IconButton from "@/components/ui/IconButton";
import EmptyState from "@/components/ui/EmptyState";

function formatDuration(sec: number): string {
  const total = Math.round(sec);
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${m}:${String(s).padStart(2, "0")}`;
}

export default function PinnedScreen() {
  const navigation = useNavigation<any>();
  const { videos, pinnedIds, togglePinned, isPrivate } = useLibraryStore();
  const setQueue = usePlayerStore((s) => s.setQueue);
  const { thumbs, load } = useThumbnails();

  const pinned = videos.filter((v) => pinnedIds.has(v.id) && !isPrivate(v.id));

  const play = (item: VideoItem) => {
    setQueue(pinned, pinned.findIndex((v) => v.id === item.id));
    navigation.navigate("Player");
  };

  return (
    <View style={styles.container}>
      <View style={styles.header}>
        <Text style={styles.title}>Pinned</Text>
      </View>
      <FlatList
        data={pinned}
        keyExtractor={(item) => item.id}
        numColumns={3}
        columnWrapperStyle={{ paddingHorizontal: spacing.lg, gap: spacing.md }}
        contentContainerStyle={{ paddingTop: spacing.sm, paddingBottom: spacing.xxl, gap: spacing.lg }}
        ListEmptyComponent={
          <EmptyState icon="📌" title="Nothing pinned yet" message="Pin a video in Library to keep it at the top." />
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
              <IconButton size={28} variant="filled" style={styles.unpinButton} onPress={() => togglePinned(item.id)}>
                <Ionicons name="close" size={14} color={colors.white} />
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
  unpinButton: { position: "absolute", top: spacing.xs, right: spacing.xs },
});
