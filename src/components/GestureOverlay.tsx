import React, { useRef, useState } from "react";
import { View, Text, StyleSheet, Dimensions } from "react-native";
import { Gesture, GestureDetector } from "react-native-gesture-handler";
import * as Brightness from "expo-brightness";
import { VolumeManager } from "react-native-volume-manager";
import { colors, typography, spacing, radius } from "@/theme";
import ProgressBar from "@/components/ui/ProgressBar";

const { width: SCREEN_W } = Dimensions.get("window");

interface HudState {
  icon: string;
  label: string;
  fraction?: number; // 0-1, renders a bar under the label when present
}

interface Props {
  durationSec: number;
  positionSec: number;
  onSeekPreview: (deltaSec: number) => void;
  onSeekCommit: (deltaSec: number) => void;
  onSingleTap: () => void;
  onDoubleTapLeft: () => void; // rewind 10s
  onDoubleTapRight: () => void; // forward 10s
  onPinchScale?: (scale: number) => void; // live pinch-to-zoom scale
  onPinchEnd?: () => void;
  onLongPressStart?: () => void; // hold anywhere -> temporary 2x
  onLongPressEnd?: () => void;
}

/**
 * MX Player / YouTube-style gestures:
 *  - vertical drag on the left third  -> screen brightness
 *  - vertical drag on the right third -> system volume
 *  - horizontal drag anywhere         -> seek preview, committed on release
 *  - single tap                       -> toggle controls visibility
 *  - double tap left/right            -> +/- 10s
 *  - pinch                            -> zoom the video (live scale)
 *  - long press (hold)                -> temporary 2x playback while held
 */
export function GestureOverlay(props: Props) {
  const [hud, setHud] = useState<HudState | null>(null);
  const startX = useRef(0);
  const startBrightness = useRef(0.5);
  const startVolume = useRef(0.5);

  const showHud = (h: HudState) => setHud(h);
  const hideHud = () => setHud(null);

  const verticalGesture = (side: "brightness" | "volume") =>
    Gesture.Pan()
      .onStart(async () => {
        if (side === "brightness") {
          const b = await Brightness.getBrightnessAsync();
          startBrightness.current = b;
        } else {
          const v = await VolumeManager.getVolume();
          startVolume.current = typeof v === "number" ? v : v.volume;
        }
      })
      .onUpdate(async (e) => {
        const delta = -e.translationY / 300; // full screen height drag = full range
        if (side === "brightness") {
          const next = Math.max(0, Math.min(1, startBrightness.current + delta));
          await Brightness.setBrightnessAsync(next);
          showHud({ icon: "🔆", label: `${Math.round(next * 100)}%`, fraction: next });
        } else {
          const next = Math.max(0, Math.min(1, startVolume.current + delta));
          await VolumeManager.setVolume(next);
          showHud({ icon: "🔊", label: `${Math.round(next * 100)}%`, fraction: next });
        }
      })
      .onEnd(() => setTimeout(hideHud, 500));

  const seekGesture = Gesture.Pan()
    .onStart((e) => {
      startX.current = e.absoluteX;
    })
    .onUpdate((e) => {
      const deltaX = e.absoluteX - startX.current;
      const deltaSec = (deltaX / SCREEN_W) * 90; // full-width drag = +/-90s
      props.onSeekPreview(deltaSec);
      showHud({ icon: deltaSec >= 0 ? "⏩" : "⏪", label: `${deltaSec >= 0 ? "+" : ""}${Math.round(deltaSec)}s` });
    })
    .onEnd((e) => {
      const deltaX = e.absoluteX - startX.current;
      const deltaSec = (deltaX / SCREEN_W) * 90;
      props.onSeekCommit(deltaSec);
      hideHud();
    });

  const singleTap = Gesture.Tap().onEnd(() => props.onSingleTap());
  const doubleTapLeft = Gesture.Tap().numberOfTaps(2).onEnd(() => props.onDoubleTapLeft());
  const doubleTapRight = Gesture.Tap().numberOfTaps(2).onEnd(() => props.onDoubleTapRight());

  const longPress = Gesture.LongPress()
    .minDuration(350)
    .onStart(() => {
      props.onLongPressStart?.();
      showHud({ icon: "⏩⏩", label: "2× Speed" });
    })
    .onEnd(() => {
      props.onLongPressEnd?.();
      hideHud();
    })
    .onFinalize(() => {
      // Covers the case where the finger is lifted without a clean onEnd
      // (e.g. gesture cancellation) so playback rate never gets stuck at 2x.
      props.onLongPressEnd?.();
    });

  const pinch = Gesture.Pinch()
    .onUpdate((e) => {
      props.onPinchScale?.(e.scale);
    })
    .onEnd(() => props.onPinchEnd?.());

  const leftZone = Gesture.Exclusive(doubleTapLeft, verticalGesture("brightness"), singleTap);
  const rightZone = Gesture.Exclusive(doubleTapRight, verticalGesture("volume"), singleTap);
  const centerZone = Gesture.Exclusive(seekGesture, singleTap);
  const zoomAndHold = Gesture.Simultaneous(pinch, longPress);

  return (
    <GestureDetector gesture={zoomAndHold}>
      <View style={StyleSheet.absoluteFill} pointerEvents="box-none">
        <View style={styles.row}>
          <GestureDetector gesture={leftZone}>
            <View style={styles.zone} />
          </GestureDetector>
          <GestureDetector gesture={centerZone}>
            <View style={styles.zoneCenter} />
          </GestureDetector>
          <GestureDetector gesture={rightZone}>
            <View style={styles.zone} />
          </GestureDetector>
        </View>
        {hud && (
          <View style={styles.hud} pointerEvents="none">
            <Text style={styles.hudIcon}>{hud.icon}</Text>
            <Text style={styles.hudText}>{hud.label}</Text>
            {typeof hud.fraction === "number" && (
              <ProgressBar progress={hud.fraction} height={4} style={{ width: 100, marginTop: spacing.xs }} />
            )}
          </View>
        )}
      </View>
    </GestureDetector>
  );
}

const styles = StyleSheet.create({
  row: { flex: 1, flexDirection: "row" },
  zone: { flex: 1 },
  zoneCenter: { flex: 1.4 },
  hud: {
    position: "absolute",
    top: "45%",
    alignSelf: "center",
    alignItems: "center",
    backgroundColor: colors.overlay,
    paddingHorizontal: spacing.lg,
    paddingVertical: spacing.md,
    borderRadius: radius.lg,
  },
  hudIcon: { fontSize: 22 },
  hudText: { ...typography.bodyStrong, color: colors.textPrimary, marginTop: 2 },
});
