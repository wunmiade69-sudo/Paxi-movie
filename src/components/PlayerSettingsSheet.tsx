import React from "react";
import { Modal, View, Text, ScrollView, Pressable, StyleSheet } from "react-native";
import { Ionicons } from "@expo/vector-icons";
import { usePlayerStore, SPEEDS, ASPECT_RATIOS } from "@/store/playerStore";
import { useSubtitleStyleStore, SUBTITLE_COLORS, SUBTITLE_SIZES, SubtitlePosition } from "@/store/subtitleStyleStore";
import { AudioTrackOption } from "@/types";
import { colors, typography, spacing, radius } from "@/theme";
import Chip from "@/components/ui/Chip";

interface Props {
  visible: boolean;
  onClose: () => void;
  audioTracks: AudioTrackOption[];
  onSelectAudioTrack: (index: number) => void;
  hasSubtitles: boolean;
  statsLines: string[];
}

const SLEEP_OPTIONS = [
  { label: "15 min", minutes: 15 },
  { label: "30 min", minutes: 30 },
  { label: "45 min", minutes: 45 },
  { label: "60 min", minutes: 60 },
];

/**
 * One bottom sheet for every playback setting, so the control bar itself
 * stays clean (play/pause/seek + a handful of quick actions) and advanced
 * options live in one predictable place instead of scattered across rows.
 */
export default function PlayerSettingsSheet({ visible, onClose, audioTracks, onSelectAudioTrack, hasSubtitles, statsLines }: Props) {
  const speedIndex = usePlayerStore((s) => s.speedIndex);
  const setSpeedIndex = usePlayerStore((s) => s.setSpeedIndex);
  const repeatMode = usePlayerStore((s) => s.repeatMode);
  const toggleRepeat = usePlayerStore((s) => s.toggleRepeat);
  const shuffle = usePlayerStore((s) => s.shuffle);
  const toggleShuffle = usePlayerStore((s) => s.toggleShuffle);
  const aspectRatio = usePlayerStore((s) => s.aspectRatio);
  const setAspectRatio = usePlayerStore((s) => s.setAspectRatio);
  const sleepTimerEndsAt = usePlayerStore((s) => s.sleepTimerEndsAt);
  const setSleepTimer = usePlayerStore((s) => s.setSleepTimer);
  const subtitlesEnabled = usePlayerStore((s) => s.subtitlesEnabled);
  const toggleSubtitles = usePlayerStore((s) => s.toggleSubtitles);

  const subStyle = useSubtitleStyleStore();

  return (
    <Modal visible={visible} animationType="slide" transparent onRequestClose={onClose}>
      <Pressable style={styles.backdrop} onPress={onClose} />
      <View style={styles.sheet}>
        <View style={styles.handle} />
        <View style={styles.headerRow}>
          <Text style={styles.title}>Playback Settings</Text>
          <Pressable onPress={onClose} hitSlop={12}>
            <Ionicons name="close" size={22} color={colors.textSecondary} />
          </Pressable>
        </View>

        <ScrollView showsVerticalScrollIndicator={false}>
          <Section title="Playback Speed">
            <Row>
              {SPEEDS.map((s, i) => (
                <Chip key={s} label={`${s}×`} selected={i === speedIndex} onPress={() => setSpeedIndex(i)} />
              ))}
            </Row>
          </Section>

          <Section title="Repeat & Shuffle">
            <Row>
              <Chip label={repeatMode === "off" ? "Repeat: Off" : repeatMode === "all" ? "Repeat: All" : "Repeat: One"} onPress={toggleRepeat} selected={repeatMode !== "off"} />
              <Chip label={shuffle ? "Shuffle: On" : "Shuffle: Off"} onPress={toggleShuffle} selected={shuffle} />
            </Row>
          </Section>

          <Section title="Aspect Ratio">
            <Row>
              {ASPECT_RATIOS.map((mode) => (
                <Chip key={mode} label={mode[0].toUpperCase() + mode.slice(1)} selected={aspectRatio === mode} onPress={() => setAspectRatio(mode)} />
              ))}
            </Row>
          </Section>

          <Section title="Sleep Timer">
            <Row>
              {SLEEP_OPTIONS.map((opt) => (
                <Chip key={opt.minutes} label={opt.label} onPress={() => setSleepTimer(opt.minutes)} selected={false} />
              ))}
              <Chip label="Off" selected={!sleepTimerEndsAt} onPress={() => setSleepTimer(null)} />
            </Row>
          </Section>

          {audioTracks.length > 1 && (
            <Section title="Audio Track">
              <Row>
                {audioTracks.map((t) => (
                  <Chip
                    key={t.index}
                    label={t.title || t.language || `Track ${t.index + 1}`}
                    selected={!!t.selected}
                    onPress={() => onSelectAudioTrack(t.index)}
                  />
                ))}
              </Row>
            </Section>
          )}

          <Section title="Subtitles">
            <Row>
              <Chip label={subtitlesEnabled ? "On" : "Off"} selected={subtitlesEnabled} onPress={toggleSubtitles} disabled={!hasSubtitles} />
            </Row>
            {!hasSubtitles && <Text style={styles.hint}>No .srt file found next to this video.</Text>}

            {subtitlesEnabled && (
              <>
                <Text style={styles.subLabel}>Size</Text>
                <Row>
                  {SUBTITLE_SIZES.map((size) => (
                    <Chip key={size} label={String(size)} selected={subStyle.fontSize === size} onPress={() => subStyle.update({ fontSize: size })} />
                  ))}
                </Row>

                <Text style={styles.subLabel}>Color</Text>
                <Row>
                  {SUBTITLE_COLORS.map((c) => (
                    <Pressable
                      key={c}
                      onPress={() => subStyle.update({ textColor: c })}
                      style={[styles.swatch, { backgroundColor: c }, subStyle.textColor === c && styles.swatchActive]}
                    />
                  ))}
                </Row>

                <Text style={styles.subLabel}>Background</Text>
                <Row>
                  {[0, 0.3, 0.6, 0.9].map((op) => (
                    <Chip key={op} label={op === 0 ? "None" : `${Math.round(op * 100)}%`} selected={subStyle.bgOpacity === op} onPress={() => subStyle.update({ bgOpacity: op })} />
                  ))}
                </Row>

                <Text style={styles.subLabel}>Position</Text>
                <Row>
                  {(["top", "middle", "bottom"] as SubtitlePosition[]).map((pos) => (
                    <Chip key={pos} label={pos[0].toUpperCase() + pos.slice(1)} selected={subStyle.position === pos} onPress={() => subStyle.update({ position: pos })} />
                  ))}
                </Row>

                <Row>
                  <Chip label={subStyle.outline ? "Outline: On" : "Outline: Off"} selected={subStyle.outline} onPress={() => subStyle.update({ outline: !subStyle.outline })} />
                </Row>
              </>
            )}
          </Section>

          <Section title="Equalizer">
            <Text style={styles.hint}>
              Not available in this build — react-native-video doesn't expose audio band controls, and adding one needs a
              separate native audio-DSP module. Flagging as a real gap rather than a fake slider.
            </Text>
          </Section>

          <Section title="Playback Info">
            {statsLines.map((line) => (
              <Text key={line} style={styles.statLine}>{line}</Text>
            ))}
          </Section>
        </ScrollView>
      </View>
    </Modal>
  );
}

function Section({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <View style={styles.section}>
      <Text style={styles.sectionTitle}>{title}</Text>
      {children}
    </View>
  );
}

function Row({ children }: { children: React.ReactNode }) {
  return <View style={styles.row}>{children}</View>;
}

const styles = StyleSheet.create({
  backdrop: { flex: 1, backgroundColor: "rgba(0,0,0,0.5)" },
  sheet: {
    backgroundColor: colors.backgroundElevated,
    borderTopLeftRadius: radius.xl,
    borderTopRightRadius: radius.xl,
    paddingHorizontal: spacing.lg,
    paddingTop: spacing.sm,
    paddingBottom: spacing.xxl,
    maxHeight: "80%",
  },
  handle: { width: 40, height: 4, borderRadius: 2, backgroundColor: colors.border, alignSelf: "center", marginBottom: spacing.md },
  headerRow: { flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: spacing.md },
  title: { ...typography.h3, color: colors.textPrimary },
  section: { marginBottom: spacing.lg },
  sectionTitle: { ...typography.captionStrong, color: colors.textSecondary, marginBottom: spacing.sm, textTransform: "uppercase", letterSpacing: 0.5 },
  subLabel: { ...typography.caption, color: colors.textTertiary, marginTop: spacing.sm, marginBottom: spacing.xs },
  row: { flexDirection: "row", flexWrap: "wrap", gap: spacing.sm },
  hint: { ...typography.caption, color: colors.textTertiary, marginTop: spacing.xs },
  statLine: { ...typography.caption, color: colors.textPrimary, marginBottom: 2 },
  swatch: { width: 28, height: 28, borderRadius: radius.pill, borderWidth: 2, borderColor: "transparent" },
  swatchActive: { borderColor: colors.gold },
});
