import { create } from "zustand";
import AsyncStorage from "@react-native-async-storage/async-storage";
import { VideoItem, RepeatMode } from "@/types";

const PREFS_KEY = "paxi:player_prefs";

export const SPEEDS = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
export const ASPECT_RATIOS = ["contain", "cover", "stretch"] as const;
export type AspectRatioMode = (typeof ASPECT_RATIOS)[number];

interface PlayerState {
  queue: VideoItem[];
  currentIndex: number;
  repeatMode: RepeatMode;
  shuffle: boolean;
  speedIndex: number;
  subtitlesEnabled: boolean;
  subtitlePath?: string;
  sleepTimerEndsAt: number | null; // epoch ms, null = off
  aspectRatio: AspectRatioMode;
  autoResume: boolean; // whether Player should seek back to last position on load

  setQueue: (items: VideoItem[], startIndex?: number) => void;
  playAt: (index: number) => void;
  playNext: () => void;
  playPrevious: () => void;
  toggleRepeat: () => void;
  toggleShuffle: () => void;
  cycleSpeed: () => void;
  setSpeedIndex: (index: number) => void;
  setSubtitle: (path?: string) => void;
  toggleSubtitles: () => void;
  setSleepTimer: (minutes: number | null) => void;
  cycleAspectRatio: () => void;
  setAspectRatio: (mode: AspectRatioMode) => void;
  setAutoResume: (value: boolean) => void;

  hydratePrefs: () => Promise<void>;
  current: () => VideoItem | undefined;
}

function persistPrefs(state: { speedIndex: number; aspectRatio: AspectRatioMode; autoResume: boolean }) {
  AsyncStorage.setItem(
    PREFS_KEY,
    JSON.stringify({ speedIndex: state.speedIndex, aspectRatio: state.aspectRatio, autoResume: state.autoResume })
  ).catch(() => {});
}

function shuffledOrder(length: number, exceptIndex: number): number[] {
  const idx = Array.from({ length }, (_, i) => i).filter((i) => i !== exceptIndex);
  for (let i = idx.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [idx[i], idx[j]] = [idx[j], idx[i]];
  }
  return [exceptIndex, ...idx];
}

export const usePlayerStore = create<PlayerState>((set, get) => ({
  queue: [],
  currentIndex: -1,
  repeatMode: "off",
  shuffle: false,
  speedIndex: SPEEDS.indexOf(1.0),
  subtitlesEnabled: false,
  subtitlePath: undefined,
  sleepTimerEndsAt: null,
  aspectRatio: "contain",
  autoResume: true,

  hydratePrefs: async () => {
    const raw = await AsyncStorage.getItem(PREFS_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      set({
        speedIndex: typeof parsed.speedIndex === "number" ? parsed.speedIndex : SPEEDS.indexOf(1.0),
        aspectRatio: ASPECT_RATIOS.includes(parsed.aspectRatio) ? parsed.aspectRatio : "contain",
        autoResume: typeof parsed.autoResume === "boolean" ? parsed.autoResume : true,
      });
    }
  },

  setQueue: (items, startIndex = 0) => set({ queue: items, currentIndex: startIndex }),

  playAt: (index) => {
    const { queue } = get();
    if (index < 0 || index >= queue.length) return;
    set({ currentIndex: index });
  },

  playNext: () => {
    const { queue, currentIndex, repeatMode, shuffle } = get();
    if (queue.length === 0) return;
    if (repeatMode === "one") {
      set({ currentIndex: currentIndex }); // caller should seek(0) + play
      return;
    }
    let nextIndex: number;
    if (shuffle) {
      const order = shuffledOrder(queue.length, currentIndex);
      nextIndex = order[1] ?? currentIndex;
    } else {
      nextIndex = currentIndex + 1;
    }
    if (nextIndex >= queue.length) {
      if (repeatMode === "all") nextIndex = 0;
      else return; // end of queue
    }
    set({ currentIndex: nextIndex });
  },

  playPrevious: () => {
    const { queue, currentIndex } = get();
    if (queue.length === 0) return;
    const prevIndex = currentIndex <= 0 ? 0 : currentIndex - 1;
    set({ currentIndex: prevIndex });
  },

  toggleRepeat: () =>
    set((s) => ({
      repeatMode: s.repeatMode === "off" ? "all" : s.repeatMode === "all" ? "one" : "off",
    })),

  toggleShuffle: () => set((s) => ({ shuffle: !s.shuffle })),

  cycleSpeed: () =>
    set((s) => {
      const next = { speedIndex: (s.speedIndex + 1) % SPEEDS.length };
      persistPrefs({ ...s, ...next });
      return next;
    }),
  setSpeedIndex: (index) => {
    const speedIndex = Math.max(0, Math.min(SPEEDS.length - 1, index));
    set({ speedIndex });
    persistPrefs({ ...get(), speedIndex });
  },

  setSubtitle: (path) => set({ subtitlePath: path, subtitlesEnabled: !!path }),
  toggleSubtitles: () => set((s) => ({ subtitlesEnabled: !s.subtitlesEnabled })),

  setSleepTimer: (minutes) =>
    set({ sleepTimerEndsAt: minutes ? Date.now() + minutes * 60_000 : null }),

  cycleAspectRatio: () =>
    set((s) => {
      const i = ASPECT_RATIOS.indexOf(s.aspectRatio);
      const next = { aspectRatio: ASPECT_RATIOS[(i + 1) % ASPECT_RATIOS.length] };
      persistPrefs({ ...s, ...next });
      return next;
    }),
  setAspectRatio: (mode) => {
    set({ aspectRatio: mode });
    persistPrefs({ ...get(), aspectRatio: mode });
  },
  setAutoResume: (value) => {
    set({ autoResume: value });
    persistPrefs({ ...get(), autoResume: value });
  },

  current: () => {
    const { queue, currentIndex } = get();
    return queue[currentIndex];
  },
}));
