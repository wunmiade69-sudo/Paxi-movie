import React, { useEffect, useState } from "react";
import { View, Text, TextInput, FlatList, Pressable, StyleSheet, Alert } from "react-native";
import { useNavigation } from "@react-navigation/native";
import { Ionicons } from "@expo/vector-icons";
import { usePlaylistStore } from "@/store/playlistStore";
import { useLibraryStore } from "@/store/libraryStore";
import { colors, typography, spacing, radius } from "@/theme";
import Card from "@/components/ui/Card";
import EmptyState from "@/components/ui/EmptyState";

export default function PlaylistScreen() {
  const navigation = useNavigation<any>();
  const { playlists, hydrate, create, remove } = usePlaylistStore();
  const { togglePrivatePlaylist, isPrivatePlaylist } = useLibraryStore();
  const [newName, setNewName] = useState("");

  useEffect(() => {
    hydrate();
  }, []);

  const visiblePlaylists = playlists.filter((p) => !isPrivatePlaylist(p.id));

  const onCreate = () => {
    if (!newName.trim()) return;
    create(newName.trim());
    setNewName("");
  };

  const onDelete = (id: string, name: string) => {
    Alert.alert("Delete playlist?", `"${name}" will be removed. Videos themselves aren't affected.`, [
      { text: "Cancel", style: "cancel" },
      { text: "Delete", style: "destructive", onPress: () => remove(id) },
    ]);
  };

  return (
    <View style={styles.container}>
      <View style={styles.header}>
        <Text style={styles.title}>Playlists</Text>
      </View>

      <View style={styles.newRow}>
        <TextInput
          value={newName}
          onChangeText={setNewName}
          placeholder="New playlist name"
          placeholderTextColor={colors.textTertiary}
          style={styles.input}
          onSubmitEditing={onCreate}
        />
        <Pressable style={styles.addBtn} onPress={onCreate} disabled={!newName.trim()}>
          <Ionicons name="add" size={22} color={newName.trim() ? colors.background : colors.disabled} />
        </Pressable>
      </View>

      <FlatList
        data={visiblePlaylists}
        keyExtractor={(p) => p.id}
        contentContainerStyle={{ padding: spacing.lg, gap: spacing.md }}
        ListEmptyComponent={
          <EmptyState icon="🎵" title="No playlists yet" message="Create one above, or add videos to a new playlist from Library." />
        }
        renderItem={({ item }) => (
          <Card onPress={() => navigation.navigate("PlaylistDetail", { playlistId: item.id, name: item.name })} style={styles.row}>
            <Ionicons name="list" size={22} color={colors.gold} />
            <View style={{ flex: 1, marginLeft: spacing.md }}>
              <Text style={styles.rowTitle}>{item.name}</Text>
              <Text style={styles.rowMeta}>{item.videoIds.length} video{item.videoIds.length === 1 ? "" : "s"}</Text>
            </View>
            <Pressable onPress={() => togglePrivatePlaylist(item.id)} hitSlop={10} style={{ marginRight: spacing.md }}>
              <Ionicons name="lock-closed-outline" size={18} color={colors.textTertiary} />
            </Pressable>
            <Pressable onPress={() => onDelete(item.id, item.name)} hitSlop={10}>
              <Ionicons name="trash-outline" size={18} color={colors.textTertiary} />
            </Pressable>
          </Card>
        )}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.background },
  header: { paddingHorizontal: spacing.lg, paddingTop: spacing.lg },
  title: { ...typography.h1, color: colors.textPrimary },
  newRow: { flexDirection: "row", gap: spacing.sm, paddingHorizontal: spacing.lg, marginTop: spacing.md },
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
  addBtn: { width: 42, height: 42, borderRadius: radius.md, backgroundColor: colors.gold, alignItems: "center", justifyContent: "center" },
  row: { flexDirection: "row", alignItems: "center" },
  rowTitle: { ...typography.bodyStrong, color: colors.textPrimary },
  rowMeta: { ...typography.caption, color: colors.textSecondary, marginTop: 2 },
});
