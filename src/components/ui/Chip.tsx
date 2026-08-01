import React from "react";
import { Pressable, Text, StyleSheet } from "react-native";
import { colors, typography, spacing, radius } from "@/theme";

interface ChipProps {
  label: string;
  icon?: React.ReactNode;
  selected?: boolean;
  onPress?: () => void;
}

export default function Chip({ label, icon, selected, onPress }: ChipProps) {
  return (
    <Pressable
      onPress={onPress}
      style={({ pressed }) => [styles.base, selected && styles.selected, pressed && { opacity: 0.8 }]}
    >
      {icon}
      <Text style={[styles.label, selected && styles.labelSelected]}>{label}</Text>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  base: {
    flexDirection: "row",
    alignItems: "center",
    gap: spacing.xs,
    backgroundColor: colors.card,
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: radius.pill,
    paddingHorizontal: spacing.md,
    paddingVertical: spacing.sm,
  },
  selected: {
    backgroundColor: colors.gold,
    borderColor: colors.gold,
  },
  label: {
    ...typography.captionStrong,
    color: colors.textPrimary,
  },
  labelSelected: {
    color: colors.background,
  },
});
