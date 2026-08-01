import { create } from "zustand";
import AsyncStorage from "@react-native-async-storage/async-storage";

const KEY = "paxi:playlists";

export interface Playlist {
  id: string;
  name: string;
  videoIds: string[];
  createdAt: number;
}

interface PlaylistState {
  playlists: Playlist[];
  hydrated: boolean;

  hydrate: () => Promise<void>;
  create: (name: string) => Playlist;
  rename: (id: string, name: string) => void;
  remove: (id: string) => void;
  addVideos: (playlistId: string, videoIds: string[]) => void;
  removeVideo: (playlistId: string, videoId: string) => void;
}

function persist(playlists: Playlist[]) {
  AsyncStorage.setItem(KEY, JSON.stringify(playlists)).catch(() => {});
}

export const usePlaylistStore = create<PlaylistState>((set, get) => ({
  playlists: [],
  hydrated: false,

  hydrate: async () => {
    const raw = await AsyncStorage.getItem(KEY);
    set({ playlists: raw ? JSON.parse(raw) : [], hydrated: true });
  },

  create: (name) => {
    const playlist: Playlist = { id: `pl_${Date.now()}`, name: name.trim() || "Untitled Playlist", videoIds: [], createdAt: Date.now() };
    const playlists = [...get().playlists, playlist];
    set({ playlists });
    persist(playlists);
    return playlist;
  },

  rename: (id, name) => {
    const playlists = get().playlists.map((p) => (p.id === id ? { ...p, name } : p));
    set({ playlists });
    persist(playlists);
  },

  remove: (id) => {
    const playlists = get().playlists.filter((p) => p.id !== id);
    set({ playlists });
    persist(playlists);
  },

  addVideos: (playlistId, videoIds) => {
    const playlists = get().playlists.map((p) =>
      p.id === playlistId ? { ...p, videoIds: [...new Set([...p.videoIds, ...videoIds])] } : p
    );
    set({ playlists });
    persist(playlists);
  },

  removeVideo: (playlistId, videoId) => {
    const playlists = get().playlists.map((p) =>
      p.id === playlistId ? { ...p, videoIds: p.videoIds.filter((id) => id !== videoId) } : p
    );
    set({ playlists });
    persist(playlists);
  },
}));
