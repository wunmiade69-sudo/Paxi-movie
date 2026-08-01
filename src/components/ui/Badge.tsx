import React from "react";
import { View, Text, StyleSheet } from "react-native";
import { colors, typography, spacing, radius } from "@/theme";

type Tone = "gold" | "success" | "warning" | "error" | "neutral";

interface BadgeProps {
  label: string;
  tone?: Tone;
}

const toneStyles: Record<Tone, { bg: string; fg: string }> = {
  gold: { bg: colors.gold, fg: colors.background },
  success: { bg: "rgba(63,191,95,0.15)", fg: colors.success },
  warning: { bg: "rgba(232,145,45,0.15)", fg: colors.warning },
  error: { bg: "rgba(226,76,76,0.15)", fg: colors.error },
  neutral: { bg: colors.cardAlt, fg: colors.textSecondary },
};

export default function Badge({ label, tone = "neutral" }: BadgeProps) {
  const t = toneStyles[tone];
  return (
    <View style={[styles.base, { backgroundColor: t.bg }]}>
      <Text style={[styles.text, { color: t.fg }]}>{label}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  base: {
    alignSelf: "flex-start",
    borderRadius: radius.sm,
    paddingHorizontal: spacing.sm,
    paddingVertical: 3,
  },
  text: {
    ...typography.micro,
  },
});
