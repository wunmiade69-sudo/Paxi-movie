import React from "react";
import { View, StyleSheet } from "react-native";
import { colors } from "@/theme";
import EmptyState from "@/components/ui/EmptyState";

export default function DownloadsScreen() {
  return (
    <View style={styles.container}>
      <EmptyState
        icon="⬇"
        title="No downloads yet"
        message="Downloaded videos will appear here. Download support is coming in a later update."
      />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.background },
});
