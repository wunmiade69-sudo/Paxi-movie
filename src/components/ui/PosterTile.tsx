import React from "react";
import { View, Text, Image, Pressable, StyleSheet, ViewStyle, StyleProp } from "react-native";
import { colors, typography, spacing, radius } from "@/theme";
import ProgressBar from "./ProgressBar";

interface PosterTileProps {
  title: string;
  imageUri?: string;
  /** e.g. "1h 58m" or "S02E04" */
  subtitle?: string;
  /** 0–1. When set, a gold progress bar renders under the thumbnail. */
  progress?: number;
  /** portrait = poster grid (Library/Recently Added), landscape = Continue Watching row */
  orientation?: "portrait" | "landscape";
  badge?: string; // e.g. "PREMIUM", "NEW"
  onPress?: () => void;
  onLongPress?: () => void;
  selected?: boolean; // multi-select highlight
  style?: StyleProp<ViewStyle>;
}

const SIZES = {
  portrait: { width: 110, height: 155 },
  landscape: { width: 160, height: 90 },
};

export default function PosterTile({
  title,
  imageUri,
  subtitle,
  progress,
  orientation = "portrait",
  badge,
  onPress,
  onLongPress,
  selected,
  style,
}: PosterTileProps) {
  const size = SIZES[orientation];

  return (
    <Pressable
      onPress={onPress}
      onLongPress={onLongPress}
      style={({ pressed }) => [{ width: size.width }, pressed && styles.pressed, style]}
    >
      <View style={[styles.imageWrap, { width: size.width, height: size.height }, selected && styles.imageWrapSelected]}>
        {imageUri ? (
          <Image source={{ uri: imageUri }} style={StyleSheet.absoluteFill} resizeMode="cover" />
        ) : (
          <View style={[StyleSheet.absoluteFill, styles.placeholder]}>
            <Text style={styles.placeholderText}>🎬</Text>
          </View>
        )}

        {badge ? (
          <View style={styles.badge}>
            <Text style={styles.badgeText}>{badge}</Text>
          </View>
        ) : null}

        {typeof progress === "number" && (
          <View style={styles.progressOverlay}>
            <Text style={styles.progressText}>{Math.round(progress * 100)}%</Text>
            <ProgressBar progress={progress} height={3} style={{ marginTop: 4 }} />
          </View>
        )}

        {selected && (
          <View style={styles.selectedCheck}>
            <Text style={styles.selectedCheckText}>✓</Text>
          </View>
        )}
      </View>

      <Text style={styles.title} numberOfLines={1}>
        {title}
      </Text>
      {subtitle ? (
        <Text style={styles.subtitle} numberOfLines={1}>
          {subtitle}
        </Text>
      ) : null}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  pressed: { opacity: 0.75 },
  imageWrap: {
    borderRadius: radius.md,
    overflow: "hidden",
    backgroundColor: colors.card,
  },
  imageWrapSelected: {
    borderWidth: 3,
    borderColor: colors.gold,
  },
  selectedCheck: {
    position: "absolute",
    top: spacing.xs,
    right: spacing.xs,
    width: 22,
    height: 22,
    borderRadius: radius.pill,
    backgroundColor: colors.gold,
    alignItems: "center",
    justifyContent: "center",
  },
  selectedCheckText: {
    color: colors.background,
    fontSize: 13,
    fontWeight: "700",
  },
  placeholder: {
    alignItems: "center",
    justifyContent: "center",
  },
  placeholderText: {
    fontSize: 28,
    opacity: 0.4,
  },
  badge: {
    position: "absolute",
    top: spacing.xs,
    left: spacing.xs,
    backgroundColor: colors.gold,
    borderRadius: radius.sm,
    paddingHorizontal: spacing.xs,
    paddingVertical: 2,
  },
  badgeText: {
    ...typography.micro,
    color: colors.background,
  },
  progressOverlay: {
    position: "absolute",
    left: 0,
    right: 0,
    bottom: 0,
    paddingHorizontal: spacing.xs,
    paddingBottom: spacing.xs,
    paddingTop: spacing.lg,
    backgroundColor: "rgba(0,0,0,0.45)", // scrim for legibility — swap for a linear-gradient fade if expo-linear-gradient gets added later
  },
  progressText: {
    ...typography.micro,
    color: colors.white,
  },
  title: {
    ...typography.captionStrong,
    color: colors.textPrimary,
    marginTop: spacing.xs,
  },
  subtitle: {
    ...typography.caption,
    color: colors.textSecondary,
    marginTop: 1,
  },
});
