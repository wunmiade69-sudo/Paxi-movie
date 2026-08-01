import { create } from "zustand";
import AsyncStorage from "@react-native-async-storage/async-storage";

const KEY = "paxi:subtitle_style";

export type SubtitlePosition = "bottom" | "middle" | "top";

export interface SubtitleStyle {
  fontSize: number; // px
  textColor: string;
  bgOpacity: number; // 0-1, background behind the text block
  position: SubtitlePosition;
  outline: boolean; // text shadow / outline for legibility over bright video
}

export const SUBTITLE_COLORS = ["#FFFFFF", "#D4AF37", "#FFEB3B", "#4FC3F7", "#FF8A80"];
export const SUBTITLE_SIZES = [14, 16, 18, 22, 26];

const DEFAULTS: SubtitleStyle = {
  fontSize: 16,
  textColor: "#FFFFFF",
  bgOpacity: 0,
  position: "bottom",
  outline: true,
};

interface SubtitleStyleState extends SubtitleStyle {
  hydrate: () => Promise<void>;
  update: (patch: Partial<SubtitleStyle>) => void;
}

function persist(style: SubtitleStyle) {
  AsyncStorage.setItem(KEY, JSON.stringify(style)).catch(() => {});
}

export const useSubtitleStyleStore = create<SubtitleStyleState>((set, get) => ({
  ...DEFAULTS,

  hydrate: async () => {
    const raw = await AsyncStorage.getItem(KEY);
    if (raw) set(JSON.parse(raw));
  },

  update: (patch) => {
    const next = { ...get(), ...patch };
    set(patch);
    persist({
      fontSize: next.fontSize,
      textColor: next.textColor,
      bgOpacity: next.bgOpacity,
      position: next.position,
      outline: next.outline,
    });
  },
}));
