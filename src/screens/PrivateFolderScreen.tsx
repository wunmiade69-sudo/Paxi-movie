import React, { useEffect, useState, useCallback } from "react";
import { View, Text, TextInput, FlatList, Pressable, StyleSheet, Alert, AppState, AppStateStatus, Image } from "react-native";
import { useNavigation, useFocusEffect } from "@react-navigation/native";
import * as LocalAuthentication from "expo-local-authentication";
import { Ionicons } from "@expo/vector-icons";
import { useLibraryStore } from "@/store/libraryStore";
import { usePlayerStore } from "@/store/playerStore";
import { usePlaylistStore } from "@/store/playlistStore";
import { useThumbnails } from "@/hooks/useThumbnails";
import { VideoItem } from "@/types";
import { colors, typography, spacing, radius } from "@/theme";
import Button from "@/components/ui/Button";
import Card from "@/components/ui/Card";
import EmptyState from "@/components/ui/EmptyState";

function formatDuration(sec: number): string {
  const total = Math.round(sec);
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${m}:${String(s).padStart(2, "0")}`;
}

/** A vault tile that hides its thumbnail behind a blur-style cover until
 * tapped once — shoulder-surfing protection even after the vault itself
 * is unlocked. This is an in-app UI choice, not device-level hiding (see
 * the note in libraryStore.ts about files not being encrypted on disk). */
function VaultTile({ item, thumbUri, onPress }: { item: VideoItem; thumbUri?: string; onPress: () => void }) {
  const [revealed, setRevealed] = useState(false);
  return (
    <Pressable
      style={styles.tile}
      onPress={() => (revealed ? onPress() : setRevealed(true))}
    >
      {revealed && thumbUri ? (
        <View style={styles.tileThumbWrap}>
          <Image source={{ uri: thumbUri }} style={StyleSheet.absoluteFill} resizeMode="cover" />
        </View>
      ) : null}
      {!revealed && (
        <View style={styles.tileHidden}>
          <Ionicons name="eye-off-outline" size={22} color={colors.textTertiary} />
          <Text style={styles.tileHiddenText}>Tap to reveal</Text>
        </View>
      )}
      {revealed && (
        <View style={styles.tileRevealed}>
          <Ionicons name="play-circle" size={28} color={colors.gold} />
        </View>
      )}
      <Text style={styles.tileTitle} numberOfLines={1}>{revealed ? item.filename : "Hidden video"}</Text>
      <Text style={styles.tileMeta}>{formatDuration(item.durationSec)}</Text>
    </Pressable>
  );
}

const AUTO_LOCK_ON_BACKGROUND = true;

export default function PrivateFolderScreen() {
  const navigation = useNavigation<any>();
  const { videos, privateIds, hydrate, getPin, setPin, removeFromPrivate } = useLibraryStore();
  const setQueue = usePlayerStore((s) => s.setQueue);
  const { playlists, hydrate: hydratePlaylists } = usePlaylistStore();
  const isPrivatePlaylist = useLibraryStore((s) => s.isPrivatePlaylist);
  const { thumbs, load } = useThumbnails();

  const [storedPin, setStoredPin] = useState<string | null | undefined>(undefined);
  const [unlocked, setUnlocked] = useState(false);
  const [input, setInput] = useState("");
  const [confirmInput, setConfirmInput] = useState("");
  const [biometricAvailable, setBiometricAvailable] = useState(false);
  const [checkingBiometric, setCheckingBiometric] = useState(false);

  useEffect(() => {
    hydrate();
    hydratePlaylists();
    getPin().then(setStoredPin);
    LocalAuthentication.hasHardwareAsync()
      .then((hw) => hw && LocalAuthentication.isEnrolledAsync())
      .then((enrolled) => setBiometricAvailable(!!enrolled))
      .catch(() => setBiometricAvailable(false));
  }, []);

  // Auto-lock: re-lock whenever the app backgrounds, and whenever this
  // screen loses focus (user navigates away). This isn't a rolling
  // idle-timer while the screen stays open and visible — it's a real,
  // simpler form of auto-lock, not the full "N minutes of inactivity"
  // spec, and that gap is worth knowing about before relying on it.
  useEffect(() => {
    if (!AUTO_LOCK_ON_BACKGROUND) return;
    const sub = AppState.addEventListener("change", (state: AppStateStatus) => {
      if (state !== "active") setUnlocked(false);
    });
    return () => sub.remove();
  }, []);

  useFocusEffect(
    useCallback(() => {
      return () => setUnlocked(false);
    }, [])
  );

  const privateVideos = videos.filter((v) => privateIds.has(v.id));
  const vaultPlaylists = playlists.filter((p) => isPrivatePlaylist(p.id));

  const tryBiometric = async () => {
    setCheckingBiometric(true);
    try {
      const result = await LocalAuthentication.authenticateAsync({ promptMessage: "Unlock Private Vault" });
      if (result.success) setUnlocked(true);
    } finally {
      setCheckingBiometric(false);
    }
  };

  if (storedPin === undefined) return null; // loading

  if (storedPin === null) {
    return (
      <View style={styles.center}>
        <Ionicons name="lock-closed" size={36} color={colors.gold} style={{ marginBottom: spacing.lg }} />
        <Text style={styles.title}>Set a PIN for your Private Vault</Text>
        <TextInput
          style={styles.input}
          keyboardType="number-pad"
          secureTextEntry
          maxLength={6}
          placeholder="New PIN"
          placeholderTextColor={colors.textTertiary}
          value={input}
          onChangeText={setInput}
        />
        <TextInput
          style={styles.input}
          keyboardType="number-pad"
          secureTextEntry
          maxLength={6}
          placeholder="Confirm PIN"
          placeholderTextColor={colors.textTertiary}
          value={confirmInput}
          onChangeText={setConfirmInput}
        />
        <Button
          label="Set PIN"
          onPress={async () => {
            if (input.length < 4) return Alert.alert("PIN too short", "Use at least 4 digits.");
            if (input !== confirmInput) return Alert.alert("PINs don't match");
            await setPin(input);
            setStoredPin(input);
            setUnlocked(true);
          }}
        />
      </View>
    );
  }

  if (!unlocked) {
    return (
      <View style={styles.center}>
        <Ionicons name="lock-closed" size={36} color={colors.gold} style={{ marginBottom: spacing.lg }} />
        <Text style={styles.title}>Enter PIN</Text>
        <TextInput
          style={styles.input}
          keyboardType="number-pad"
          secureTextEntry
          maxLength={6}
          value={input}
          onChangeText={setInput}
          autoFocus
        />
        <Button
          label="Unlock"
          onPress={() => {
            if (input === storedPin) setUnlocked(true);
            else Alert.alert("Wrong PIN");
            setInput("");
          }}
        />
        {biometricAvailable && (
          <Button
            label={checkingBiometric ? "Checking..." : "Use Biometric Unlock"}
            variant="secondary"
            onPress={tryBiometric}
            disabled={checkingBiometric}
            style={{ marginTop: spacing.md }}
          />
        )}
      </View>
    );
  }

  return (
    <View style={styles.container}>
      <View style={styles.header}>
        <Text style={styles.headerTitle}>Private Vault</Text>
        <Pressable onPress={() => setUnlocked(false)} hitSlop={8}>
          <Ionicons name="lock-open-outline" size={20} color={colors.gold} />
        </Pressable>
      </View>

      {vaultPlaylists.length > 0 && (
        <View style={styles.playlistSection}>
          <Text style={styles.sectionLabel}>Vault Playlists</Text>
          {vaultPlaylists.map((p) => (
            <Card
              key={p.id}
              onPress={() => navigation.navigate("PlaylistDetail", { playlistId: p.id, name: p.name })}
              style={styles.playlistRow}
            >
              <Ionicons name="list" size={18} color={colors.gold} />
              <Text style={styles.playlistName}>{p.name}</Text>
              <Text style={styles.playlistMeta}>{p.videoIds.length}</Text>
            </Card>
          ))}
        </View>
      )}

      <FlatList
        data={privateVideos}
        keyExtractor={(item) => item.id}
        numColumns={3}
        columnWrapperStyle={{ paddingHorizontal: spacing.lg, gap: spacing.md }}
        contentContainerStyle={{ paddingTop: spacing.sm, paddingBottom: spacing.xxl, gap: spacing.lg }}
        ListEmptyComponent={
          <EmptyState icon="🔒" title="Nothing hidden yet" message="Tap the lock icon on any video in Library to hide it here." />
        }
        renderItem={({ item }) => {
          load(item);
          return (
            <View>
              <VaultTile
                item={item}
                thumbUri={thumbs[item.id]}
                onPress={() => {
                  setQueue(privateVideos, privateVideos.findIndex((v) => v.id === item.id));
                  navigation.navigate("Player");
                }}
              />
              <Pressable style={styles.unhideBtn} onPress={() => removeFromPrivate(item.id)}>
                <Text style={styles.unhideText}>Unhide</Text>
              </Pressable>
            </View>
          );
        }}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.background },
  center: { flex: 1, alignItems: "center", justifyContent: "center", padding: spacing.xxl, backgroundColor: colors.background },
  header: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    paddingHorizontal: spacing.lg,
    paddingTop: spacing.lg,
  },
  headerTitle: { ...typography.h1, color: colors.textPrimary },
  title: { ...typography.h3, color: colors.textPrimary, marginBottom: spacing.lg, textAlign: "center" },
  input: {
    backgroundColor: colors.card,
    borderWidth: 1,
    borderColor: colors.border,
    color: colors.textPrimary,
    width: 180,
    textAlign: "center",
    fontSize: 22,
    letterSpacing: 8,
    borderRadius: radius.md,
    paddingVertical: spacing.md,
    marginBottom: spacing.md,
  },
  playlistSection: { paddingHorizontal: spacing.lg, marginTop: spacing.md, marginBottom: spacing.sm },
  sectionLabel: { ...typography.captionStrong, color: colors.textSecondary, marginBottom: spacing.sm, textTransform: "uppercase", letterSpacing: 0.5 },
  playlistRow: { flexDirection: "row", alignItems: "center", gap: spacing.sm, marginBottom: spacing.sm },
  playlistName: { ...typography.body, color: colors.textPrimary, flex: 1 },
  playlistMeta: { ...typography.caption, color: colors.textSecondary },
  tile: { width: 110 },
  tileThumbWrap: { width: 110, height: 155, borderRadius: radius.md, overflow: "hidden", backgroundColor: colors.card },
  tileHidden: {
    width: 110,
    height: 155,
    borderRadius: radius.md,
    backgroundColor: colors.card,
    alignItems: "center",
    justifyContent: "center",
    borderWidth: 1,
    borderColor: colors.border,
    borderStyle: "dashed",
  },
  tileHiddenText: { ...typography.micro, color: colors.textTertiary, marginTop: spacing.xs },
  tileRevealed: {
    position: "absolute",
    top: 0,
    left: 0,
    width: 110,
    height: 155,
    alignItems: "center",
    justifyContent: "center",
    backgroundColor: "rgba(0,0,0,0.25)",
  },
  tileTitle: { ...typography.captionStrong, color: colors.textPrimary, marginTop: spacing.xs },
  tileMeta: { ...typography.caption, color: colors.textSecondary },
  unhideBtn: { marginTop: 2 },
  unhideText: { ...typography.caption, color: colors.gold },
});
