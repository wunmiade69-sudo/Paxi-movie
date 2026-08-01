import React from "react";
import { Pressable, StyleSheet, ViewStyle, StyleProp } from "react-native";
import { colors, radius } from "@/theme";

interface IconButtonProps {
  children: React.ReactNode; // pass an icon element (svg/emoji/text)
  onPress?: () => void;
  size?: number;
  active?: boolean; // true = gold background (e.g. selected playback speed)
  variant?: "plain" | "filled"; // filled = translucent dark circle (over video)
  disabled?: boolean;
  style?: StyleProp<ViewStyle>;
}

export default function IconButton({
  children,
  onPress,
  size = 44,
  active,
  variant = "plain",
  disabled,
  style,
}: IconButtonProps) {
  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      style={({ pressed }) => [
        {
          width: size,
          height: size,
          borderRadius: radius.pill,
          alignItems: "center",
          justifyContent: "center",
        },
        variant === "filled" && styles.filled,
        active && styles.active,
        pressed && !disabled && styles.pressed,
        disabled && styles.disabled,
        style,
      ]}
    >
      {children}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  filled: {
    backgroundColor: "rgba(0,0,0,0.45)",
  },
  active: {
    backgroundColor: colors.gold,
  },
  pressed: {
    opacity: 0.7,
  },
  disabled: {
    opacity: 0.35,
  },
});
