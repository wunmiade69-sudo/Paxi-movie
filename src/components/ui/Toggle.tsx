import React from "react";
import { Switch } from "react-native";
import { colors } from "@/theme";

interface ToggleProps {
  value: boolean;
  onValueChange: (value: boolean) => void;
  disabled?: boolean;
}

export default function Toggle({ value, onValueChange, disabled }: ToggleProps) {
  return (
    <Switch
      value={value}
      onValueChange={onValueChange}
      disabled={disabled}
      trackColor={{ false: colors.cardAlt, true: colors.goldMuted }}
      thumbColor={value ? colors.gold : colors.textTertiary}
      ios_backgroundColor={colors.cardAlt}
    />
  );
}
