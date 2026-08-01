import { create } from "zustand";
import AsyncStorage from "@react-native-async-storage/async-storage";

const PROGRESS_KEY = "paxi:watch_progress";

export interface WatchProgressEntry {
  positionSec: number;
  durationSec: number;
  updatedAt: number; // epoch ms — doubles as "last watched" timestamp
  totalWatchedSec: number; // cumulative real playback time, not just last position
}

interface ProgressState {
  byId: Record<string, WatchProgressEntry>;
  hydrated: boolean;

  hydrate: () => Promise<void>;
  /** watchedDeltaSec: real seconds of playback since the last call, for totalWatchedSec. */
  markProgress: (id: string, positionSec: number, durationSec: number, watchedDeltaSec?: number) => void;
  clearProgress: (id: string) => void;
  clearAll: () => void;

  /** 0–1, or undefined if we've never tracked this video. */
  getFraction: (id: string) => number | undefined;
  /** Entries sorted most-recently-watched first, excluding anything >= 95% done. */
  continueWatching: () => Array<{ id: string } & WatchProgressEntry>;
  /** Full watch history, most recent first — used by Recently Watched. */
  history: () => Array<{ id: string } & WatchProgressEntry>;
}

let writeTimer: ReturnType<typeof setTimeout> | null = null;
function persist(byId: Record<string, WatchProgressEntry>) {
  if (writeTimer) clearTimeout(writeTimer);
  writeTimer = setTimeout(() => {
    AsyncStorage.setItem(PROGRESS_KEY, JSON.stringify(byId)).catch(() => {});
  }, 800);
}

export const useProgressStore = create<ProgressState>((set, get) => ({
  byId: {},
  hydrated: false,

  hydrate: async () => {
    const raw = await AsyncStorage.getItem(PROGRESS_KEY);
    const parsed = raw ? JSON.parse(raw) : {};
    // Backfill totalWatchedSec for entries saved before this field existed.
    for (const key of Object.keys(parsed)) {
      if (typeof parsed[key].totalWatchedSec !== "number") parsed[key].totalWatchedSec = 0;
    }
    set({ byId: parsed, hydrated: true });
  },

  markProgress: (id, positionSec, durationSec, watchedDeltaSec = 0) => {
    const prior = get().byId[id];
    const totalWatchedSec = (prior?.totalWatchedSec ?? 0) + Math.max(0, watchedDeltaSec);
    const byId = { ...get().byId, [id]: { positionSec, durationSec, updatedAt: Date.now(), totalWatchedSec } };
    set({ byId });
    persist(byId);
  },

  clearProgress: (id) => {
    const byId = { ...get().byId };
    delete byId[id];
    set({ byId });
    persist(byId);
  },

  clearAll: () => {
    set({ byId: {} });
    persist({});
  },

  getFraction: (id) => {
    const entry = get().byId[id];
    if (!entry || entry.durationSec <= 0) return undefined;
    return Math.min(1, entry.positionSec / entry.durationSec);
  },

  continueWatching: () => {
    const { byId } = get();
    return Object.entries(byId)
      .map(([id, entry]) => ({ id, ...entry }))
      .filter((e) => e.durationSec > 0 && e.positionSec / e.durationSec < 0.95)
      .sort((a, b) => b.updatedAt - a.updatedAt);
  },

  history: () => {
    const { byId } = get();
    return Object.entries(byId)
      .map(([id, entry]) => ({ id, ...entry }))
      .sort((a, b) => b.updatedAt - a.updatedAt);
  },
}));
