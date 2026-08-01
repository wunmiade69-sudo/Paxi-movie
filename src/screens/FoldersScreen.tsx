import React, { useEffect, useState, useCallback } from "react";
import { View, Text, FlatList, StyleSheet, RefreshControl } from "react-native";
import { useNavigation } from "@react-navigation/native";
import { Ionicons } from "@expo/vector-icons";
import { getFolders, FolderSummary } from "@/services/library";
import { colors, typography, spacing } from "@/theme";
import Card from "@/components/ui/Card";
import EmptyState from "@/components/ui/EmptyState";

export default function FoldersScreen() {
  const navigation = useNavigation<any>();
  const [folders, setFolders] = useState<FolderSummary[]>([]);
  const [loading, setLoading] = useState(false);

  const refresh = useCallback(async () => {
    setLoading(true);
    setFolders(await getFolders());
    setLoading(false);
  }, []);

  useEffect(() => {
    refresh();
  }, []);

  return (
    <View style={styles.container}>
      <View style={styles.header}>
        <Text style={styles.title}>Folders</Text>
      </View>
      <FlatList
        data={folders}
        keyExtractor={(f) => f.id}
        contentContainerStyle={{ padding: spacing.lg, gap: spacing.md }}
        refreshControl={<RefreshControl refreshing={loading} onRefresh={refresh} tintColor={colors.gold} />}
        ListEmptyComponent={
          !loading ? <EmptyState icon="📁" title="No video folders found" message="Pull down to refresh." /> : null
        }
        renderItem={({ item }) => (
          <Card
            onPress={() => navigation.navigate("FolderVideos", { albumId: item.id, title: item.title })}
            style={styles.row}
          >
            <Ionicons name="folder" size={22} color={colors.gold} />
            <View style={{ flex: 1, marginLeft: spacing.md }}>
              <Text style={styles.folderTitle}>{item.title}</Text>
              <Text style={styles.folderMeta}>
                {item.videoCount} video{item.videoCount === 1 ? "" : "s"}
              </Text>
            </View>
            <Ionicons name="chevron-forward" size={18} color={colors.textTertiary} />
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
  row: { flexDirection: "row", alignItems: "center" },
  folderTitle: { ...typography.bodyStrong, color: colors.textPrimary },
  folderMeta: { ...typography.caption, color: colors.textSecondary, marginTop: 2 },
});
