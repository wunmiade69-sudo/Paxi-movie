import { create } from "zustand";
import AsyncStorage from "@react-native-async-storage/async-storage";
import { VideoItem } from "@/types";

const FAVORITES_KEY = "paxi:favorites";
const PRIVATE_KEY = "paxi:private_ids";
const PRIVATE_PIN_KEY = "paxi:private_pin";
const PINNED_KEY = "paxi:pinned_ids";
const PRIVATE_PLAYLISTS_KEY = "paxi:private_playlist_ids";

interface LibraryState {
  videos: VideoItem[];
  favorites: Set<string>;
  privateIds: Set<string>;
  pinnedIds: Set<string>;
  privatePlaylistIds: Set<string>;
  loading: boolean;

  setVideos: (videos: VideoItem[]) => void;
  addVideo: (video: VideoItem) => void;
  setLoading: (loading: boolean) => void;

  toggleFavorite: (id: string) => Promise<void>;
  isFavorite: (id: string) => boolean;

  addToPrivate: (id: string) => Promise<void>;
  removeFromPrivate: (id: string) => Promise<void>;
  isPrivate: (id: string) => boolean;

  togglePinned: (id: string) => Promise<void>;
  isPinned: (id: string) => boolean;

  togglePrivatePlaylist: (playlistId: string) => Promise<void>;
  isPrivatePlaylist: (playlistId: string) => boolean;

  hydrate: () => Promise<void>;

  getPin: () => Promise<string | null>;
  setPin: (pin: string) => Promise<void>;
}

export const useLibraryStore = create<LibraryState>((set, get) => ({
  videos: [],
  favorites: new Set(),
  privateIds: new Set(),
  pinnedIds: new Set(),
  privatePlaylistIds: new Set(),
  loading: false,

  setVideos: (videos) => set({ videos }),
  addVideo: (video) => set((s) => ({ videos: [video, ...s.videos] })),
  setLoading: (loading) => set({ loading }),

  toggleFavorite: async (id) => {
    const favs = new Set(get().favorites);
    favs.has(id) ? favs.delete(id) : favs.add(id);
    set({ favorites: favs });
    await AsyncStorage.setItem(FAVORITES_KEY, JSON.stringify([...favs]));
  },
  isFavorite: (id) => get().favorites.has(id),

  addToPrivate: async (id) => {
    const priv = new Set(get().privateIds);
    priv.add(id);
    set({ privateIds: priv });
    await AsyncStorage.setItem(PRIVATE_KEY, JSON.stringify([...priv]));
  },
  removeFromPrivate: async (id) => {
    const priv = new Set(get().privateIds);
    priv.delete(id);
    set({ privateIds: priv });
    await AsyncStorage.setItem(PRIVATE_KEY, JSON.stringify([...priv]));
  },
  isPrivate: (id) => get().privateIds.has(id),

  togglePinned: async (id) => {
    const pinned = new Set(get().pinnedIds);
    pinned.has(id) ? pinned.delete(id) : pinned.add(id);
    set({ pinnedIds: pinned });
    await AsyncStorage.setItem(PINNED_KEY, JSON.stringify([...pinned]));
  },
  isPinned: (id) => get().pinnedIds.has(id),

  togglePrivatePlaylist: async (playlistId) => {
    const nextSet = new Set(get().privatePlaylistIds);
    nextSet.has(playlistId) ? nextSet.delete(playlistId) : nextSet.add(playlistId);
    set({ privatePlaylistIds: nextSet });
    await AsyncStorage.setItem(PRIVATE_PLAYLISTS_KEY, JSON.stringify([...nextSet]));
  },
  isPrivatePlaylist: (playlistId) => get().privatePlaylistIds.has(playlistId),

  hydrate: async () => {
    const [favRaw, privRaw, pinnedRaw, privPlaylistRaw] = await Promise.all([
      AsyncStorage.getItem(FAVORITES_KEY),
      AsyncStorage.getItem(PRIVATE_KEY),
      AsyncStorage.getItem(PINNED_KEY),
      AsyncStorage.getItem(PRIVATE_PLAYLISTS_KEY),
    ]);
    set({
      favorites: new Set(favRaw ? JSON.parse(favRaw) : []),
      privateIds: new Set(privRaw ? JSON.parse(privRaw) : []),
      pinnedIds: new Set(pinnedRaw ? JSON.parse(pinnedRaw) : []),
      privatePlaylistIds: new Set(privPlaylistRaw ? JSON.parse(privPlaylistRaw) : []),
    });
  },

  getPin: async () => AsyncStorage.getItem(PRIVATE_PIN_KEY),
  setPin: async (pin) => AsyncStorage.setItem(PRIVATE_PIN_KEY, pin),
}));

/**
 * Note on "Private folder": this hides videos from the main library view
 * behind a PIN, using an id list in AsyncStorage — the files themselves stay
 * where MediaLibrary found them. That's usually enough (nothing shows in the
 * main list without the PIN), but the files are not encrypted on disk. If
 * you want true at-rest encryption, the next step is copying the file into
 * app-private storage (expo-file-system's documentDirectory, not visible to
 * other apps or a file manager) and encrypting it there, which costs extra
 * disk space and copy time — worth adding once the rest of the app is solid.
 */
