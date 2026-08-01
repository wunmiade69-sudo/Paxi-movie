import React, { useMemo } from "react";
import { View, Text, FlatList, StyleSheet } from "react-native";
import { useNavigation, useRoute } from "@react-navigation/native";
import { usePlaylistStore } from "@/store/playlistStore";
import { useLibraryStore } from "@/store/libraryStore";
import { usePlayerStore } from "@/store/playerStore";
import { useThumbnails } from "@/hooks/useThumbnails";
import { VideoItem } from "@/types";
import { colors, typography, spacing } from "@/theme";
import PosterTile from "@/components/ui/PosterTile";
import IconButton from "@/components/ui/IconButton";
import EmptyState from "@/components/ui/EmptyState";
import { Ionicons } from "@expo/vector-icons";

function formatDuration(sec: number): string {
  const total = Math.round(sec);
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${m}:${String(s).padStart(2, "0")}`;
}

export default function PlaylistDetailScreen() {
  const navigation = useNavigation<any>();
  const route = useRoute<any>();
  const { playlistId, name } = route.params as { playlistId: string; name: string };

  const playlist = usePlaylistStore((s) => s.playlists.find((p) => p.id === playlistId));
  const removeVideo = usePlaylistStore((s) => s.removeVideo);
  const videos = useLibraryStore((s) => s.videos);
  const isPrivate = useLibraryStore((s) => s.isPrivate);
  const setQueue = usePlayerStore((s) => s.setQueue);
  const { thumbs, load } = useThumbnails();

  const items = useMemo(() => {
    if (!playlist) return [];
    const byId: Record<string, VideoItem> = {};
    for (const v of videos) byId[v.id] = v;
    return playlist.videoIds.map((id) => byId[id]).filter((v): v is VideoItem => !!v && !isPrivate(v.id));
  }, [playlist, videos, isPrivate]);

  const play = (item: VideoItem) => {
    setQueue(items, items.findIndex((v) => v.id === item.id));
    navigation.navigate("Player");
  };

  return (
    <View style={styles.container}>
      <View style={styles.header}>
        <Text style={styles.title}>{name}</Text>
      </View>
      <FlatList
        data={items}
        keyExtractor={(item) => item.id}
        numColumns={3}
        columnWrapperStyle={{ paddingHorizontal: spacing.lg, gap: spacing.md }}
        contentContainerStyle={{ paddingTop: spacing.sm, paddingBottom: spacing.xxl, gap: spacing.lg }}
        ListEmptyComponent={
          <EmptyState icon="🎵" title="This playlist is empty" message="Add videos from Library using multi-select." />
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
              <IconButton size={28} variant="filled" style={styles.removeButton} onPress={() => removeVideo(playlistId, item.id)}>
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
  removeButton: { position: "absolute", top: spacing.xs, right: spacing.xs },
});
