import React, { useState } from "react";
import { Modal, View, Text, TextInput, FlatList, Pressable, StyleSheet } from "react-native";
import { Ionicons } from "@expo/vector-icons";
import { usePlaylistStore } from "@/store/playlistStore";
import { colors, typography, spacing, radius } from "@/theme";
import Button from "@/components/ui/Button";

interface Props {
  visible: boolean;
  onClose: () => void;
  videoIds: string[];
  onAdded?: () => void;
}

export default function AddToPlaylistSheet({ visible, onClose, videoIds, onAdded }: Props) {
  const { playlists, create, addVideos } = usePlaylistStore();
  const [newName, setNewName] = useState("");

  const addTo = (playlistId: string) => {
    addVideos(playlistId, videoIds);
    onAdded?.();
    onClose();
  };

  const createAndAdd = () => {
    if (!newName.trim()) return;
    const playlist = create(newName.trim());
    addVideos(playlist.id, videoIds);
    setNewName("");
    onAdded?.();
    onClose();
  };

  return (
    <Modal visible={visible} animationType="slide" transparent onRequestClose={onClose}>
      <Pressable style={styles.backdrop} onPress={onClose} />
      <View style={styles.sheet}>
        <View style={styles.handle} />
        <Text style={styles.title}>Add {videoIds.length > 1 ? `${videoIds.length} videos` : "video"} to playlist</Text>

        <View style={styles.newRow}>
          <TextInput
            value={newName}
            onChangeText={setNewName}
            placeholder="New playlist name"
            placeholderTextColor={colors.textTertiary}
            style={styles.input}
          />
          <Button label="Create" size="sm" onPress={createAndAdd} disabled={!newName.trim()} />
        </View>

        <FlatList
          data={playlists}
          keyExtractor={(p) => p.id}
          style={{ marginTop: spacing.md }}
          ListEmptyComponent={<Text style={styles.hint}>No playlists yet — create one above.</Text>}
          renderItem={({ item }) => (
            <Pressable style={styles.row} onPress={() => addTo(item.id)}>
              <Ionicons name="list" size={18} color={colors.gold} />
              <Text style={styles.rowText}>{item.name}</Text>
              <Text style={styles.rowMeta}>{item.videoIds.length}</Text>
            </Pressable>
          )}
        />
      </View>
    </Modal>
  );
}

const styles = StyleSheet.create({
  backdrop: { flex: 1, backgroundColor: "rgba(0,0,0,0.5)" },
  sheet: {
    backgroundColor: colors.backgroundElevated,
    borderTopLeftRadius: radius.xl,
    borderTopRightRadius: radius.xl,
    padding: spacing.lg,
    maxHeight: "70%",
  },
  handle: { width: 40, height: 4, borderRadius: 2, backgroundColor: colors.border, alignSelf: "center", marginBottom: spacing.md },
  title: { ...typography.h3, color: colors.textPrimary, marginBottom: spacing.md },
  newRow: { flexDirection: "row", gap: spacing.sm, alignItems: "center" },
  input: {
    flex: 1,
    backgroundColor: colors.card,
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: radius.md,
    paddingHorizontal: spacing.md,
    height: 42,
    color: colors.textPrimary,
    ...typography.body,
  },
  row: { flexDirection: "row", alignItems: "center", gap: spacing.sm, paddingVertical: spacing.md, borderBottomWidth: 1, borderBottomColor: colors.border },
  rowText: { ...typography.body, color: colors.textPrimary, flex: 1 },
  rowMeta: { ...typography.caption, color: colors.textSecondary },
  hint: { ...typography.caption, color: colors.textTertiary, textAlign: "center", paddingVertical: spacing.lg },
});
