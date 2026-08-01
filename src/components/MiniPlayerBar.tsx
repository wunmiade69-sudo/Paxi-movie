import React from "react";
import { View, Text, Pressable, StyleSheet } from "react-native";
import { useNavigation } from "@react-navigation/native";
import { usePlayerStore } from "@/store/playerStore";
import { useProgressStore } from "@/store/progressStore";
import { colors, typography, spacing, radius, elevation } from "@/theme";
import ProgressBar from "@/components/ui/ProgressBar";
import IconButton from "@/components/ui/IconButton";

/**
 * Sits just above the bottom tab bar, like a streaming app's now-playing
 * strip. Tap it to jump back into the full player. The close (×) button
 * clears the queue — a real, wired action (unlike a play/pause control
 * here, which would need playback state lifted out of PlayerScreen first;
 * that's part of the Player refactor, not faked here).
 */
export default function MiniPlayerBar() {
  const navigation = useNavigation<any>();
  const current = usePlayerStore((s) => s.current());
  const setQueue = usePlayerStore((s) => s.setQueue);
  const fraction = useProgressStore((s) => (current ? s.getFraction(current.id) : undefined));

  if (!current) return null;

  return (
    <Pressable style={styles.wrap} onPress={() => navigation.navigate("Player")}>
      <View style={styles.thumb}>
        <Text style={styles.thumbText}>🎬</Text>
      </View>
      <View style={styles.info}>
        <Text style={styles.title} numberOfLines={1}>
          {current.filename}
        </Text>
        <ProgressBar progress={fraction ?? 0} height={3} style={{ marginTop: spacing.xs }} />
      </View>
      <IconButton size={32} onPress={() => setQueue([], 0)}>
        <Text style={styles.close}>✕</Text>
      </IconButton>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  wrap: {
    flexDirection: "row",
    alignItems: "center",
    backgroundColor: colors.backgroundElevated,
    borderRadius: radius.md,
    borderWidth: 1,
    borderColor: colors.border,
    padding: spacing.sm,
    marginHorizontal: spacing.md,
    marginBottom: spacing.sm,
    ...elevation.card,
  },
  thumb: {
    width: 36,
    height: 36,
    borderRadius: radius.sm,
    backgroundColor: colors.card,
    alignItems: "center",
    justifyContent: "center",
    marginRight: spacing.sm,
  },
  thumbText: { fontSize: 16 },
  info: { flex: 1, marginRight: spacing.sm },
  title: { ...typography.captionStrong, color: colors.textPrimary },
  close: { color: colors.textSecondary, fontSize: 14 },
});
