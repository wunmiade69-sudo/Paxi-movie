import React from "react";
import { NavigationContainer, DarkTheme } from "@react-navigation/native";
import { createNativeStackNavigator } from "@react-navigation/native-stack";
import AppDrawer from "./AppDrawer";
import PlayerScreen from "@/screens/PlayerScreen";
import FoldersScreen from "@/screens/FoldersScreen";
import FolderVideosScreen from "@/screens/FolderVideosScreen";
import PlaylistDetailScreen from "@/screens/PlaylistDetailScreen";
import { colors } from "@/theme";

export type RootStackParamList = {
  Root: undefined; // drawer + bottom tabs shell
  Player: undefined;
  Folders: undefined;
  FolderVideos: { albumId: string; title: string };
  PlaylistDetail: { playlistId: string; name: string };
};

const Stack = createNativeStackNavigator<RootStackParamList>();

const navTheme = {
  ...DarkTheme,
  colors: {
    ...DarkTheme.colors,
    background: colors.background,
    card: colors.backgroundElevated,
    primary: colors.gold,
    text: colors.textPrimary,
    border: colors.border,
  },
};

export default function RootNavigator() {
  return (
    <NavigationContainer theme={navTheme}>
      <Stack.Navigator screenOptions={{ headerShown: false }}>
        <Stack.Screen name="Root" component={AppDrawer} />
        <Stack.Screen name="Player" component={PlayerScreen} options={{ presentation: "fullScreenModal" }} />
        <Stack.Screen
          name="Folders"
          component={FoldersScreen}
          options={{ headerShown: true, title: "Folders", headerStyle: { backgroundColor: colors.backgroundElevated }, headerTintColor: colors.textPrimary }}
        />
        <Stack.Screen
          name="FolderVideos"
          component={FolderVideosScreen}
          options={({ route }) => ({
            headerShown: true,
            title: (route.params as any)?.title ?? "Folder",
            headerStyle: { backgroundColor: colors.backgroundElevated },
            headerTintColor: colors.textPrimary,
          })}
        />
        <Stack.Screen
          name="PlaylistDetail"
          component={PlaylistDetailScreen}
          options={({ route }) => ({
            headerShown: true,
            title: (route.params as any)?.name ?? "Playlist",
            headerStyle: { backgroundColor: colors.backgroundElevated },
            headerTintColor: colors.textPrimary,
          })}
        />
      </Stack.Navigator>
    </NavigationContainer>
  );
}
