import "react-native-gesture-handler";
import React, { useEffect } from "react";
import { StatusBar } from "expo-status-bar";
import { GestureHandlerRootView } from "react-native-gesture-handler";
import RootNavigator from "@/navigation/RootNavigator";
import { useLibraryStore } from "@/store/libraryStore";
import { useProgressStore } from "@/store/progressStore";
import { useSubtitleStyleStore } from "@/store/subtitleStyleStore";
import { usePlaylistStore } from "@/store/playlistStore";
import { usePlayerStore } from "@/store/playerStore";

export default function App() {
  useEffect(() => {
    useLibraryStore.getState().hydrate();
    useProgressStore.getState().hydrate();
    useSubtitleStyleStore.getState().hydrate();
    usePlaylistStore.getState().hydrate();
    usePlayerStore.getState().hydratePrefs();
  }, []);

  return (
    <GestureHandlerRootView style={{ flex: 1 }}>
      <StatusBar style="light" />
      <RootNavigator />
    </GestureHandlerRootView>
  );
}
