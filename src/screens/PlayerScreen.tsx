import React, { useEffect, useRef, useState, useCallback } from "react";
import { View, Text, TouchableOpacity, StyleSheet, Alert, ActivityIndicator, Pressable, Animated } from "react-native";
import Video, { OnLoadData, OnProgressData } from "react-native-video";
import Slider from "@react-native-community/slider";
import ViewShot from "react-native-view-shot";
import * as MediaLibrary from "expo-media-library";
import * as FileSystem from "expo-file-system";
import { activateKeepAwakeAsync, deactivateKeepAwake } from "expo-keep-awake";
import { Ionicons } from "@expo/vector-icons";
import { usePlayerStore, SPEEDS } from "@/store/playerStore";
import { useProgressStore } from "@/store/progressStore";
import { useSubtitleStyleStore } from "@/store/subtitleStyleStore";
import { findSubtitleFor, parseSrtFile, activeCueText } from "@/services/subtitles";
import { GestureOverlay } from "@/components/GestureOverlay";
import PlayerSettingsSheet from "@/components/PlayerSettingsSheet";
import { castVideo, isCastAvailable } from "@/services/cast";
import { startSleepTimer, clearSleepTimer, secondsRemaining } from "@/services/sleepTimer";
import { SubtitleCue, AudioTrackOption } from "@/types";
import { colors, typography, spacing, radius } from "@/theme";

function formatTime(totalSeconds: number): string {
  const s = Math.max(0, Math.floor(totalSeconds));
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const sec = s % 60;
  return h > 0
    ? `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}:${String(sec).padStart(2, "0")}`
    : `${String(m).padStart(2, "0")}:${String(sec).padStart(2, "0")}`;
}

function formatBytes(bytes: number): string {
  if (bytes >= 1e9) return `${(bytes / 1e9).toFixed(2)} GB`;
  if (bytes >= 1e6) return `${(bytes / 1e6).toFixed(0)} MB`;
  return `${(bytes / 1e3).toFixed(0)} KB`;
}

const RESUME_MIN_FRACTION = 0.02;
const RESUME_MAX_FRACTION = 0.95;
const MIN_ZOOM = 1;
const MAX_ZOOM = 3;

export default function PlayerScreen() {
  const speedIndex = usePlayerStore((s) => s.speedIndex);
  const subtitlesEnabled = usePlayerStore((s) => s.subtitlesEnabled);
  const sleepTimerEndsAt = usePlayerStore((s) => s.sleepTimerEndsAt);
  const aspectRatio = usePlayerStore((s) => s.aspectRatio);
  const autoResume = usePlayerStore((s) => s.autoResume);
  const current = usePlayerStore((s) => s.current());
  const playNext = usePlayerStore((s) => s.playNext);
  const playPrevious = usePlayerStore((s) => s.playPrevious);
  const repeatMode = usePlayerStore((s) => s.repeatMode);
  const setSleepTimer = usePlayerStore((s) => s.setSleepTimer);

  const markProgress = useProgressStore((s) => s.markProgress);
  const existingEntry = useProgressStore((s) => (current ? s.byId[current.id] : undefined));
  const subStyle = useSubtitleStyleStore();

  // Tracks real elapsed playback (not just position) so "total watch time"
  // in Recently Watched reflects actual viewing, not seeks/scrubbing.
  const lastTrackedPosRef = useRef(0);
  const watchedSinceMarkRef = useRef(0);
  const positionRef = useRef(0);
  const durationRef = useRef(0);

  const videoRef = useRef<Video>(null);
  const shotRef = useRef<ViewShot>(null);
  const resumeAppliedRef = useRef(false);
  const zoomBaseRef = useRef(1);

  const [paused, setPaused] = useState(false);
  const [position, setPosition] = useState(0);
  const [duration, setDuration] = useState(0);
  const [seeking, setSeeking] = useState(false);
  const [controlsVisible, setControlsVisible] = useState(true);
  const [cues, setCues] = useState<SubtitleCue[]>([]);
  const [subtitleText, setSubtitleText] = useState("");
  const [audioTracks, setAudioTracks] = useState<AudioTrackOption[]>([]);
  const [loading, setLoading] = useState(true);
  const [locked, setLocked] = useState(false);
  const [settingsVisible, setSettingsVisible] = useState(false);
  const [naturalSize, setNaturalSize] = useState<{ width: number; height: number } | null>(null);
  const [fileSizeBytes, setFileSizeBytes] = useState<number | null>(null);
  const [toast, setToast] = useState<string | null>(null);
  const [zoom, setZoom] = useState(1);
  const [tempFastForward, setTempFastForward] = useState(false);
  const toastTimer = useRef<ReturnType<typeof setTimeout>>();

  // Double-tap seek animation (YouTube/VLC-style +10/-10 flash).
  const seekFlash = useRef(new Animated.Value(0)).current;
  const [seekFlashSide, setSeekFlashSide] = useState<"left" | "right">("right");
  const [seekFlashLabel, setSeekFlashLabel] = useState("+10s");
  const playSeekFlash = (side: "left" | "right", label: string) => {
    setSeekFlashSide(side);
    setSeekFlashLabel(label);
    seekFlash.setValue(1);
    Animated.timing(seekFlash, { toValue: 0, duration: 550, useNativeDriver: true }).start();
  };

  const showToast = useCallback((text: string) => {
    setToast(text);
    if (toastTimer.current) clearTimeout(toastTimer.current);
    toastTimer.current = setTimeout(() => setToast(null), 900);
  }, []);

  useEffect(() => {
    if (!paused) activateKeepAwakeAsync();
    else deactivateKeepAwake();
    return () => deactivateKeepAwake();
  }, [paused]);

  useEffect(() => {
    setCues([]);
    setSubtitleText("");
    setPosition(0);
    setDuration(0);
    setLoading(true);
    setNaturalSize(null);
    setFileSizeBytes(null);
    setZoom(1);
    resumeAppliedRef.current = false;
    lastTrackedPosRef.current = 0;
    watchedSinceMarkRef.current = 0;
    if (!current) return;
    findSubtitleFor(current.uri).then(async (path) => {
      if (path) {
        try {
          setCues(await parseSrtFile(path));
        } catch {
          /* ignore malformed .srt */
        }
      }
    });
    FileSystem.getInfoAsync(current.uri, { size: true })
      .then((info) => {
        if (info.exists && "size" in info && typeof info.size === "number") setFileSizeBytes(info.size);
      })
      .catch(() => {});
  }, [current?.uri]);

  useEffect(() => {
    if (!sleepTimerEndsAt) {
      clearSleepTimer();
      return;
    }
    const minutes = secondsRemaining(sleepTimerEndsAt) / 60;
    startSleepTimer(minutes, () => setPaused(true));
    return () => clearSleepTimer();
  }, [sleepTimerEndsAt]);

  useEffect(() => {
    positionRef.current = position;
  }, [position]);
  useEffect(() => {
    durationRef.current = duration;
  }, [duration]);

  const flushProgress = useCallback(() => {
    if (!current || durationRef.current <= 0) return;
    const delta = watchedSinceMarkRef.current;
    watchedSinceMarkRef.current = 0;
    markProgress(current.id, positionRef.current, durationRef.current, delta);
  }, [current, markProgress]);

  // Write watch progress periodically (interval is keyed only on video
  // identity, not position, so it isn't torn down/rebuilt every tick) and
  // flush on pause/unmount too.
  useEffect(() => {
    if (!current) return;
    const id = setInterval(flushProgress, 5000);
    return () => clearInterval(id);
  }, [current?.id, flushProgress]);

  useEffect(() => {
    if (paused) flushProgress();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [paused]);

  useEffect(() => {
    return () => flushProgress();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [current?.id]);

  const onLoad = useCallback(
    (data: OnLoadData) => {
      setDuration(data.duration);
      setLoading(false);
      setNaturalSize({ width: data.naturalSize?.width ?? 0, height: data.naturalSize?.height ?? 0 });
      if (data.audioTracks) {
        setAudioTracks(
          data.audioTracks.map((t: any, i: number) => ({ index: i, language: t.language, title: t.title, selected: t.selected }))
        );
      }
      if (!resumeAppliedRef.current && autoResume && existingEntry && existingEntry.durationSec > 0) {
        const frac = existingEntry.positionSec / existingEntry.durationSec;
        if (frac > RESUME_MIN_FRACTION && frac < RESUME_MAX_FRACTION) {
          videoRef.current?.seek(existingEntry.positionSec);
          setPosition(existingEntry.positionSec);
          lastTrackedPosRef.current = existingEntry.positionSec;
        }
        resumeAppliedRef.current = true;
      }
    },
    [existingEntry, autoResume]
  );

  const onProgress = useCallback(
    (data: OnProgressData) => {
      if (!seeking) {
        const delta = data.currentTime - lastTrackedPosRef.current;
        // A normal 250ms tick advances by a fraction of a second; anything
        // larger is a seek/skip, not watched time, so don't count it.
        if (delta > 0 && delta < 2) watchedSinceMarkRef.current += delta;
        lastTrackedPosRef.current = data.currentTime;
        setPosition(data.currentTime);
        if (subtitlesEnabled) setSubtitleText(activeCueText(cues, data.currentTime));
      }
    },
    [seeking, subtitlesEnabled, cues]
  );

  const onEnd = useCallback(() => {
    if (repeatMode === "one") {
      videoRef.current?.seek(0);
      setPaused(false);
      return;
    }
    playNext();
  }, [repeatMode, playNext]);

  const seekTo = (sec: number) => {
    const clamped = Math.max(0, Math.min(duration, sec));
    videoRef.current?.seek(clamped);
    setPosition(clamped);
  };

  const takeScreenshot = async () => {
    try {
      const uri = await shotRef.current?.capture?.();
      if (!uri) return;
      const perm = await MediaLibrary.requestPermissionsAsync();
      if (perm.status !== "granted") {
        Alert.alert("Permission needed", "Allow photo/media access to save screenshots.");
        return;
      }
      await MediaLibrary.saveToLibraryAsync(uri);
      Alert.alert("Saved", "Screenshot saved to your gallery.");
    } catch (e: any) {
      Alert.alert("Screenshot failed", String(e?.message ?? e));
    }
  };

  const onCast = async () => {
    if (!isCastAvailable()) {
      Alert.alert("Cast not available", "This build doesn't include the Cast module yet - see cast.ts for the rebuild step.");
      return;
    }
    if (!current) return;
    try {
      await castVideo(current, position);
    } catch (e: any) {
      Alert.alert("Cast failed", String(e?.message ?? e));
    }
  };

  const enterPip = () => {
    (videoRef.current as any)?.enterPictureInPictureMode?.();
  };

  const onSelectAudioTrack = (index: number) => {
    (videoRef.current as any)?.setNativeProps?.({ selectedAudioTrack: { type: "index", value: index } });
    setAudioTracks((tracks) => tracks.map((t) => ({ ...t, selected: t.index === index })));
  };

  const prevSpeedIndex = useRef(speedIndex);
  useEffect(() => {
    if (prevSpeedIndex.current !== speedIndex) {
      showToast(`${SPEEDS[speedIndex]}× Playback Speed`);
      prevSpeedIndex.current = speedIndex;
    }
  }, [speedIndex, showToast]);

  const handlePinchScale = (scale: number) => {
    const next = Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, zoomBaseRef.current * scale));
    setZoom(next);
  };
  const commitZoom = () => {
    zoomBaseRef.current = zoom;
  };

  if (!current) {
    return (
      <View style={styles.center}>
        <Text style={styles.emptyText}>No video selected. Go to Library and pick something to play.</Text>
      </View>
    );
  }

  const effectiveRate = tempFastForward ? 2.0 : SPEEDS[speedIndex];
  const resizeMode = aspectRatio === "stretch" ? "stretch" : aspectRatio;

  const statsLines = [
    naturalSize && naturalSize.width > 0 ? `${naturalSize.width}×${naturalSize.height}` : null,
    `${formatTime(duration)} total`,
    fileSizeBytes != null ? formatBytes(fileSizeBytes) : null,
    `${SPEEDS[speedIndex]}× speed`,
  ].filter((l): l is string => !!l);

  return (
    <View style={styles.container}>
      <ViewShot ref={shotRef} style={StyleSheet.absoluteFill} options={{ format: "jpg", quality: 0.9 }}>
        <View style={[StyleSheet.absoluteFill, { transform: [{ scale: zoom }] }]}>
          <Video
            ref={videoRef}
            source={{ uri: current.uri }}
            style={StyleSheet.absoluteFill}
            resizeMode={resizeMode as any}
            paused={paused}
            rate={effectiveRate}
            onLoad={onLoad}
            onProgress={onProgress}
            onEnd={onEnd}
            onError={(e) => Alert.alert("Playback error", JSON.stringify(e))}
            progressUpdateInterval={250}
            pictureInPicture={false}
            playInBackground
          />
        </View>
      </ViewShot>

      {!locked && (
        <GestureOverlay
          durationSec={duration}
          positionSec={position}
          onSeekPreview={() => {}}
          onSeekCommit={(delta) => seekTo(position + delta)}
          onSingleTap={() => setControlsVisible((v) => !v)}
          onDoubleTapLeft={() => {
            seekTo(position - 10);
            playSeekFlash("left", "-10s");
          }}
          onDoubleTapRight={() => {
            seekTo(position + 10);
            playSeekFlash("right", "+10s");
          }}
          onPinchScale={handlePinchScale}
          onPinchEnd={commitZoom}
          onLongPressStart={() => setTempFastForward(true)}
          onLongPressEnd={() => setTempFastForward(false)}
        />
      )}

      {loading && (
        <View style={styles.center} pointerEvents="none">
          <ActivityIndicator size="large" color={colors.gold} />
        </View>
      )}

      {subtitlesEnabled && !!subtitleText && (
        <View
          style={[
            styles.subtitleBox,
            subStyle.position === "top" && { top: 60, bottom: undefined },
            subStyle.position === "middle" && { top: "45%", bottom: undefined },
            { backgroundColor: `rgba(0,0,0,${subStyle.bgOpacity})` },
          ]}
          pointerEvents="none"
        >
          <Text
            style={[
              styles.subtitleText,
              { fontSize: subStyle.fontSize, color: subStyle.textColor },
              subStyle.outline && styles.subtitleOutline,
            ]}
          >
            {subtitleText}
          </Text>
        </View>
      )}

      <Animated.View
        pointerEvents="none"
        style={[
          styles.seekFlash,
          seekFlashSide === "left" ? { left: "12%" } : { right: "12%" },
          { opacity: seekFlash, transform: [{ scale: seekFlash.interpolate({ inputRange: [0, 1], outputRange: [0.7, 1] }) }] },
        ]}
      >
        <Ionicons name={seekFlashSide === "left" ? "play-back" : "play-forward"} size={26} color={colors.gold} />
        <Text style={styles.seekFlashText}>{seekFlashLabel}</Text>
      </Animated.View>

      {tempFastForward && (
        <View style={styles.ffwBadge} pointerEvents="none">
          <Text style={styles.ffwBadgeText}>2× Speed</Text>
        </View>
      )}

      {toast && (
        <View style={styles.toast} pointerEvents="none">
          <Text style={styles.toastText}>{toast}</Text>
        </View>
      )}

      <Pressable
        style={styles.lockToggle}
        onLongPress={() => setLocked((v) => !v)}
        delayLongPress={locked ? 400 : 99999}
        onPress={() => {
          if (!locked) setLocked(true);
        }}
      >
        <Ionicons name={locked ? "lock-closed" : "lock-open-outline"} size={18} color={locked ? colors.gold : colors.textSecondary} />
      </Pressable>

      {locked && (
        <View style={styles.lockBanner} pointerEvents="none">
          <Ionicons name="lock-closed" size={16} color={colors.textPrimary} />
          <Text style={styles.lockBannerText}>Controls Locked — tap and hold to unlock</Text>
        </View>
      )}

      {!locked && controlsVisible && (
        <View style={styles.controlsOverlay}>
          <View style={styles.seekRow}>
            <Text style={styles.timeText}>{formatTime(position)}</Text>
            <Slider
              style={{ flex: 1 }}
              minimumValue={0}
              maximumValue={Math.max(duration, 0.1)}
              value={position}
              minimumTrackTintColor={colors.gold}
              maximumTrackTintColor={colors.border}
              thumbTintColor={colors.gold}
              onSlidingStart={() => setSeeking(true)}
              onSlidingComplete={(v) => {
                setSeeking(false);
                seekTo(v);
              }}
            />
            <Text style={styles.timeText}>{formatTime(duration)}</Text>
          </View>

          <View style={styles.mainControlsRow}>
            <IconBtn label="⏮" onPress={playPrevious} />
            <IconBtn label={paused ? "▶" : "⏸"} big onPress={() => setPaused((p) => !p)} />
            <IconBtn label="⏭" onPress={playNext} />
          </View>

          <View style={styles.secondaryRow}>
            <TextButton label="📸 Screenshot" onPress={takeScreenshot} />
            <TextButton label="⛶ PiP" onPress={enterPip} />
            <TextButton label="📺 Cast" onPress={onCast} />
            <TextButton label="⚙ Settings" onPress={() => setSettingsVisible(true)} />
          </View>
        </View>
      )}

      <PlayerSettingsSheet
        visible={settingsVisible}
        onClose={() => setSettingsVisible(false)}
        audioTracks={audioTracks}
        onSelectAudioTrack={onSelectAudioTrack}
        hasSubtitles={cues.length > 0}
        statsLines={statsLines}
      />
    </View>
  );
}

function IconBtn({ label, onPress, big }: { label: string; onPress: () => void; big?: boolean }) {
  return (
    <TouchableOpacity onPress={onPress} style={[styles.iconBtn, big && styles.iconBtnBig]}>
      <Text style={[styles.iconBtnText, big && styles.iconBtnTextBig]}>{label}</Text>
    </TouchableOpacity>
  );
}

function TextButton({ label, onPress, disabled }: { label: string; onPress: () => void; disabled?: boolean }) {
  return (
    <TouchableOpacity onPress={onPress} disabled={disabled} style={[styles.textBtn, disabled && { opacity: 0.4 }]}>
      <Text style={styles.textBtnText}>{label}</Text>
    </TouchableOpacity>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.black },
  center: { flex: 1, alignItems: "center", justifyContent: "center", padding: 24 },
  emptyText: { ...typography.body, color: colors.textSecondary, textAlign: "center" },
  subtitleBox: { position: "absolute", bottom: 90, alignSelf: "center", maxWidth: "90%", paddingHorizontal: spacing.sm, borderRadius: radius.sm },
  subtitleText: { fontWeight: "700", textAlign: "center" },
  subtitleOutline: { textShadowColor: colors.black, textShadowRadius: 4, textShadowOffset: { width: 0, height: 1 } },
  seekFlash: { position: "absolute", top: "40%", alignItems: "center" },
  seekFlashText: { ...typography.captionStrong, color: colors.gold, marginTop: 4 },
  ffwBadge: { position: "absolute", top: spacing.xxl, alignSelf: "center", backgroundColor: colors.gold, borderRadius: radius.pill, paddingHorizontal: spacing.md, paddingVertical: spacing.xs },
  ffwBadgeText: { ...typography.captionStrong, color: colors.background },
  toast: { position: "absolute", top: "20%", alignSelf: "center", backgroundColor: colors.overlay, paddingHorizontal: spacing.lg, paddingVertical: spacing.sm, borderRadius: radius.lg },
  toastText: { ...typography.bodyStrong, color: colors.gold },
  lockToggle: { position: "absolute", top: spacing.xxl, left: spacing.lg, width: 36, height: 36, borderRadius: radius.pill, backgroundColor: colors.overlay, alignItems: "center", justifyContent: "center" },
  lockBanner: { position: "absolute", bottom: spacing.xxl, alignSelf: "center", flexDirection: "row", alignItems: "center", gap: spacing.xs, backgroundColor: colors.overlay, paddingHorizontal: spacing.lg, paddingVertical: spacing.sm, borderRadius: radius.pill },
  lockBannerText: { ...typography.caption, color: colors.textPrimary },
  controlsOverlay: { position: "absolute", bottom: 0, left: 0, right: 0, backgroundColor: colors.overlay, paddingBottom: 20, paddingTop: 10, paddingHorizontal: 12 },
  seekRow: { flexDirection: "row", alignItems: "center", gap: 8 },
  timeText: { ...typography.caption, color: colors.textPrimary, width: 55, textAlign: "center" },
  mainControlsRow: { flexDirection: "row", alignItems: "center", justifyContent: "center", gap: 28, marginVertical: 10 },
  iconBtn: { padding: 10 },
  iconBtnBig: { backgroundColor: colors.gold, borderRadius: 999, width: 56, height: 56, alignItems: "center", justifyContent: "center" },
  iconBtnText: { color: colors.textPrimary, fontSize: 22 },
  iconBtnTextBig: { fontSize: 26, color: colors.background },
  secondaryRow: { flexDirection: "row", justifyContent: "space-around", marginTop: 4 },
  textBtn: { paddingVertical: 6, paddingHorizontal: 8 },
  textBtnText: { ...typography.caption, color: colors.textPrimary },
});
