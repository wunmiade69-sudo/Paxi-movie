import React from "react";
import { View, StyleSheet, ViewStyle, StyleProp } from "react-native";
import { colors, radius } from "@/theme";

interface ProgressBarProps {
  /** 0–1 */
  progress: number;
  height?: number;
  trackColor?: string;
  fillColor?: string;
  style?: StyleProp<ViewStyle>;
}

export default function ProgressBar({
  progress,
  height = 4,
  trackColor = "rgba(255,255,255,0.15)",
  fillColor = colors.gold,
  style,
}: ProgressBarProps) {
  const pct = Math.max(0, Math.min(1, progress));

  return (
    <View style={[{ height, borderRadius: radius.pill, backgroundColor: trackColor, overflow: "hidden" }, style]}>
      <View
        style={[
          StyleSheet.absoluteFill,
          { width: `${pct * 100}%`, backgroundColor: fillColor, borderRadius: radius.pill },
        ]}
      />
    </View>
  );
}
