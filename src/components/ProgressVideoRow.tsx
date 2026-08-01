import React from "react";
import { View, Text, Image, Pressable, StyleSheet } from "react-native";
import { Ionicons } from "@expo/vector-icons";
import { colors, typography, spacing, radius } from "@/theme";
import ProgressBar from "@/components/ui/ProgressBar";
import IconButton from "@/components/ui/IconButton";

function formatDuration(sec: number): string {
  const total = Math.max(0, Math.round(sec));
  const h = Math.floor(total / 3600);
  const m = Math.floor((total % 3600) / 60);
  return h > 0 ? `${h}h ${m}m` : `${m}m`;
}

function relativeTime(epochMs: number): string {
  const diffSec = (Date.now() - epochMs) / 1000;
  if (diffSec < 60) return "just now";
  if (diffSec < 3600) return `${Math.floor(diffSec / 60)}m ago`;
  if (diffSec < 86400) return `${Math.floor(diffSec / 3600)}h ago`;
  const days = Math.floor(diffSec / 86400);
  if (days < 7) return `${days}d ago`;
  return new Date(epochMs).toLocaleDateString();
}

interface Props {
  title: string;
  imageUri?: string;
  positionSec: number;
  durationSec: number;
  updatedAt: number;
  finished?: boolean;
  totalWatchedSec?: number;
  onPress: () => void;
  onRemove?: () => void;
}

export default function ProgressVideoRow({
  title,
  imageUri,
  positionSec,
  durationSec,
  updatedAt,
  finished,
  totalWatchedSec,
  onPress,
  onRemove,
}: Props) {
  const fraction = durationSec > 0 ? Math.min(1, positionSec / durationSec) : 0;
  const remaining = Math.max(0, durationSec - positionSec);

  return (
    <Pressable style={styles.row} onPress={onPress}>
      <View style={styles.thumb}>
        {imageUri ? (
          <Image source={{ uri: imageUri }} style={StyleSheet.absoluteFill} resizeMode="cover" />
        ) : (
          <Text style={styles.thumbPlaceholder}>🎬</Text>
        )}
      </View>

      <View style={styles.info}>
        <Text style={styles.title} numberOfLines={1}>{title}</Text>
        <Text style={styles.meta}>
          {finished ? "Finished" : `${formatDuration(remaining)} left`} · {relativeTime(updatedAt)}
          {typeof totalWatchedSec === "number" && totalWatchedSec > 0 ? ` · ${formatDuration(totalWatchedSec)} watched` : ""}
        </Text>
        {!finished && <ProgressBar progress={fraction} height={3} style={{ marginTop: spacing.xs }} />}
      </View>

      <View style={styles.actions}>
        <IconButton size={32} onPress={onPress}>
          <Ionicons name="play" size={16} color={colors.gold} />
        </IconButton>
        {onRemove && (
          <IconButton size={32} onPress={onRemove}>
            <Ionicons name="close" size={16} color={colors.textTertiary} />
          </IconButton>
        )}
      </View>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: "row", alignItems: "center", paddingHorizontal: spacing.lg, paddingVertical: spacing.sm },
  thumb: { width: 64, height: 64, borderRadius: radius.md, backgroundColor: colors.card, alignItems: "center", justifyContent: "center", overflow: "hidden" },
  thumbPlaceholder: { fontSize: 22, opacity: 0.5 },
  info: { flex: 1, marginLeft: spacing.md, marginRight: spacing.sm },
  title: { ...typography.bodyStrong, color: colors.textPrimary },
  meta: { ...typography.caption, color: colors.textSecondary, marginTop: 2 },
  actions: { flexDirection: "row", gap: spacing.xs },
});
