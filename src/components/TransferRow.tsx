import React from "react";
import { View, Text, StyleSheet } from "react-native";
import { TransferProgress } from "@/types";

export function TransferRowView({ item }: { item: TransferProgress }) {
  const color = item.status === "error" ? "#e5484d" : item.status === "done" ? "#30a46c" : "#5b8def";
  return (
    <View style={styles.row}>
      <Text style={styles.title} numberOfLines={1}>
        {item.title}
        {item.message ? ` — ${item.message}` : ""}
      </Text>
      <View style={styles.barTrack}>
        <View style={[styles.barFill, { width: `${item.percent}%`, backgroundColor: color }]} />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  row: { paddingVertical: 6 },
  title: { color: "#e8e8ea", fontSize: 13, marginBottom: 4 },
  barTrack: { height: 6, borderRadius: 3, backgroundColor: "#2a2a32", overflow: "hidden" },
  barFill: { height: 6, borderRadius: 3 },
});
