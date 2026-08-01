import React, { useEffect, useState, useCallback } from "react";
import { View, Text, ScrollView, Pressable, StyleSheet, Linking, Alert } from "react-native";
import Constants from "expo-constants";
import * as FileSystem from "expo-file-system";
import * as MediaLibrary from "expo-media-library";
import * as Sharing from "expo-sharing";
import { Ionicons } from "@expo/vector-icons";
import { usePlayerStore, SPEEDS, ASPECT_RATIOS } from "@/store/playerStore";
import { useSubtitleStyleStore, SUBTITLE_COLORS, SUBTITLE_SIZES, SubtitlePosition } from "@/store/subtitleStyleStore";
import { useLibraryStore } from "@/store/libraryStore";
import { usePlaylistStore } from "@/store/playlistStore";
import { useProgressStore } from "@/store/progressStore";
import { colors, typography, spacing, radius } from "@/theme";
import Card from "@/components/ui/Card";
import Chip from "@/components/ui/Chip";
import Toggle from "@/components/ui/Toggle";
import Divider from "@/components/ui/Divider";

function formatGB(bytes: number): string {
  return `${(bytes / 1e9).toFixed(1)} GB`;
}

export default function SettingsScreen() {
  const speedIndex = usePlayerStore((s) => s.speedIndex);
  const setSpeedIndex = usePlayerStore((s) => s.setSpeedIndex);
  const aspectRatio = usePlayerStore((s) => s.aspectRatio);
  const setAspectRatio = usePlayerStore((s) => s.setAspectRatio);
  const autoResume = usePlayerStore((s) => s.autoResume);
  const setAutoResume = usePlayerStore((s) => s.setAutoResume);
  const subStyle = useSubtitleStyleStore();

  const [storage, setStorage] = useState<{ free: number; total: number } | null>(null);
  const [permissionStatus, setPermissionStatus] = useState<string>("unknown");
  const [clearing, setClearing] = useState(false);

  useEffect(() => {
    // Best-effort - these APIs aren't guaranteed on every platform/SDK
    // combination, so the section just doesn't render rather than showing
    // a fake number if they fail.
    Promise.all([FileSystem.getFreeDiskStorageAsync(), FileSystem.getTotalDiskCapacityAsync()])
      .then(([free, total]) => setStorage({ free, total }))
      .catch(() => setStorage(null));

    MediaLibrary.getPermissionsAsync()
      .then((p) => setPermissionStatus(p.status))
      .catch(() => setPermissionStatus("unknown"));
  }, []);

  const clearCache = useCallback(async () => {
    setClearing(true);
    try {
      const dir = FileSystem.cacheDirectory;
      if (dir) {
        const entries = await FileSystem.readDirectoryAsync(dir);
        await Promise.all(entries.map((e) => FileSystem.deleteAsync(`${dir}${e}`, { idempotent: true })));
      }
      Alert.alert("Cache cleared", "Thumbnails will be regenerated as needed.");
    } catch (e: any) {
      Alert.alert("Couldn't clear cache", String(e?.message ?? e));
    } finally {
      setClearing(false);
    }
  }, []);

  const exportData = useCallback(async () => {
    try {
      const snapshot = {
        exportedAt: new Date().toISOString(),
        favorites: [...useLibraryStore.getState().favorites],
        pinned: [...useLibraryStore.getState().pinnedIds],
        playlists: usePlaylistStore.getState().playlists,
        watchProgress: useProgressStore.getState().byId,
        subtitleStyle: {
          fontSize: subStyle.fontSize,
          textColor: subStyle.textColor,
          bgOpacity: subStyle.bgOpacity,
          position: subStyle.position,
          outline: subStyle.outline,
        },
      };
      const path = `${FileSystem.cacheDirectory}paxi-backup-${Date.now()}.json`;
      await FileSystem.writeAsStringAsync(path, JSON.stringify(snapshot, null, 2));
      const available = await Sharing.isAvailableAsync();
      if (available) {
        await Sharing.shareAsync(path, { mimeType: "application/json" });
      } else {
        Alert.alert("Exported", `Saved to ${path}, but sharing isn't available on this device to send it elsewhere.`);
      }
    } catch (e: any) {
      Alert.alert("Export failed", String(e?.message ?? e));
    }
  }, [subStyle]);

  const appVersion = Constants.expoConfig?.version ?? "unknown";
  const appName = Constants.expoConfig?.name ?? "PAXI Movie";

  return (
    <ScrollView style={styles.container} contentContainerStyle={{ paddingBottom: spacing.xxl }}>
      <View style={styles.header}>
        <Text style={styles.title}>Settings</Text>
      </View>

      <Section title="Appearance">
        <Row label="Theme" value="Dark (only option for now)" />
      </Section>

      <Section title="Playback Defaults">
        <Text style={styles.label}>Default speed</Text>
        <ChipRow>
          {SPEEDS.map((s, i) => (
            <Chip key={s} label={`${s}×`} selected={i === speedIndex} onPress={() => setSpeedIndex(i)} />
          ))}
        </ChipRow>

        <Text style={styles.label}>Default aspect ratio</Text>
        <ChipRow>
          {ASPECT_RATIOS.map((mode) => (
            <Chip key={mode} label={mode[0].toUpperCase() + mode.slice(1)} selected={aspectRatio === mode} onPress={() => setAspectRatio(mode)} />
          ))}
        </ChipRow>

        <View style={styles.toggleRow}>
          <View style={{ flex: 1 }}>
            <Text style={styles.label}>Resume playback</Text>
            <Text style={styles.hint}>Automatically jump back to where you left off.</Text>
          </View>
          <Toggle value={autoResume} onValueChange={setAutoResume} />
        </View>
      </Section>

      <Section title="Subtitle Defaults">
        <Text style={styles.label}>Size</Text>
        <ChipRow>
          {SUBTITLE_SIZES.map((size) => (
            <Chip key={size} label={String(size)} selected={subStyle.fontSize === size} onPress={() => subStyle.update({ fontSize: size })} />
          ))}
        </ChipRow>

        <Text style={styles.label}>Color</Text>
        <View style={styles.swatchRow}>
          {SUBTITLE_COLORS.map((c) => (
            <Pressable
              key={c}
              onPress={() => subStyle.update({ textColor: c })}
              style={[styles.swatch, { backgroundColor: c }, subStyle.textColor === c && styles.swatchActive]}
            />
          ))}
        </View>

        <Text style={styles.label}>Position</Text>
        <ChipRow>
          {(["top", "middle", "bottom"] as SubtitlePosition[]).map((pos) => (
            <Chip key={pos} label={pos[0].toUpperCase() + pos.slice(1)} selected={subStyle.position === pos} onPress={() => subStyle.update({ position: pos })} />
          ))}
        </ChipRow>

        <View style={styles.toggleRow}>
          <Text style={styles.label}>Outline</Text>
          <Toggle value={subStyle.outline} onValueChange={(v) => subStyle.update({ outline: v })} />
        </View>
      </Section>

      <Section title="Storage">
        {storage ? (
          <>
            <Row label="Free space" value={formatGB(storage.free)} />
            <Row label="Total capacity" value={formatGB(storage.total)} />
          </>
        ) : (
          <Text style={styles.hint}>Storage info isn't available on this device/build.</Text>
        )}
        <Pressable style={styles.actionButton} onPress={clearCache} disabled={clearing}>
          <Ionicons name="trash-outline" size={16} color={colors.gold} />
          <Text style={styles.actionButtonText}>{clearing ? "Clearing..." : "Clear thumbnail cache"}</Text>
        </Pressable>
      </Section>

      <Section title="Permissions">
        <Row label="Media library access" value={permissionStatus} />
        <Pressable style={styles.actionButton} onPress={() => Linking.openSettings()}>
          <Ionicons name="open-outline" size={16} color={colors.gold} />
          <Text style={styles.actionButtonText}>Open app settings</Text>
        </Pressable>
      </Section>

      <Section title="Backup">
        <Text style={styles.hint}>
          Export favorites, pinned items, playlists, and watch history as a JSON file you can save or send to yourself.
        </Text>
        <Pressable style={styles.actionButton} onPress={exportData}>
          <Ionicons name="download-outline" size={16} color={colors.gold} />
          <Text style={styles.actionButtonText}>Export my data</Text>
        </Pressable>
        <Text style={styles.hint}>
          Import isn't available yet — it needs a file picker (expo-document-picker) that isn't wired into this build.
        </Text>
      </Section>

      <Section title="About">
        <Row label="App" value={appName} />
        <Row label="Version" value={String(appVersion)} />
      </Section>
    </ScrollView>
  );
}

function Section({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <View style={styles.section}>
      <Text style={styles.sectionTitle}>{title}</Text>
      <Card>{children}</Card>
    </View>
  );
}

function ChipRow({ children }: { children: React.ReactNode }) {
  return <View style={styles.chipRow}>{children}</View>;
}

function Row({ label, value }: { label: string; value: string }) {
  return (
    <View style={styles.infoRow}>
      <Text style={styles.label}>{label}</Text>
      <Text style={styles.value}>{value}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.background },
  header: { paddingHorizontal: spacing.lg, paddingTop: spacing.lg },
  title: { ...typography.h1, color: colors.textPrimary },
  section: { paddingHorizontal: spacing.lg, marginTop: spacing.lg },
  sectionTitle: { ...typography.captionStrong, color: colors.textSecondary, marginBottom: spacing.sm, textTransform: "uppercase", letterSpacing: 0.5 },
  label: { ...typography.body, color: colors.textPrimary, marginBottom: spacing.sm },
  hint: { ...typography.caption, color: colors.textTertiary, marginBottom: spacing.sm },
  value: { ...typography.body, color: colors.textSecondary },
  chipRow: { flexDirection: "row", flexWrap: "wrap", gap: spacing.sm, marginBottom: spacing.md },
  toggleRow: { flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginTop: spacing.xs },
  swatchRow: { flexDirection: "row", gap: spacing.sm, marginBottom: spacing.md },
  swatch: { width: 28, height: 28, borderRadius: radius.pill, borderWidth: 2, borderColor: "transparent" },
  swatchActive: { borderColor: colors.gold },
  infoRow: { flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: spacing.sm },
  actionButton: { flexDirection: "row", alignItems: "center", gap: spacing.sm, marginTop: spacing.xs },
  actionButtonText: { ...typography.captionStrong, color: colors.gold },
});
