import React from "react";
import { createDrawerNavigator } from "@react-navigation/drawer";
import MainTabs from "./MainTabs";
import FavoritesScreen from "@/screens/FavoritesScreen";
import PrivateFolderScreen from "@/screens/PrivateFolderScreen";
import TransferScreen from "@/screens/TransferScreen";
import NetworkStreamScreen from "@/screens/NetworkStreamScreen";
import ContinueWatchingScreen from "@/screens/ContinueWatchingScreen";
import RecentlyWatchedScreen from "@/screens/RecentlyWatchedScreen";
import PinnedScreen from "@/screens/PinnedScreen";
import { colors, typography } from "@/theme";

export type DrawerParamList = {
  MainTabs: undefined;
  Favorites: undefined;
  Private: undefined;
  Transfer: undefined;
  Network: undefined;
  ContinueWatching: undefined;
  RecentlyWatched: undefined;
  Pinned: undefined;
};

const Drawer = createDrawerNavigator<DrawerParamList>();

export default function AppDrawer() {
  return (
    <Drawer.Navigator
      screenOptions={{
        headerStyle: { backgroundColor: colors.backgroundElevated },
        headerTintColor: colors.textPrimary,
        drawerStyle: { backgroundColor: colors.backgroundElevated, width: 260 },
        drawerActiveTintColor: colors.gold,
        drawerInactiveTintColor: colors.textSecondary,
        drawerActiveBackgroundColor: colors.card,
        drawerLabelStyle: typography.body,
      }}
    >
      <Drawer.Screen name="MainTabs" component={MainTabs} options={{ title: "PAXI Movie", headerShown: false }} />
      <Drawer.Screen name="ContinueWatching" component={ContinueWatchingScreen} options={{ title: "Continue Watching" }} />
      <Drawer.Screen name="Favorites" component={FavoritesScreen} options={{ title: "Favorites" }} />
      <Drawer.Screen name="RecentlyWatched" component={RecentlyWatchedScreen} options={{ title: "Recently Watched" }} />
      <Drawer.Screen name="Pinned" component={PinnedScreen} options={{ title: "Pinned" }} />
      <Drawer.Screen name="Private" component={PrivateFolderScreen} options={{ title: "Private Vault" }} />
      <Drawer.Screen name="Transfer" component={TransferScreen} options={{ title: "Send / Receive" }} />
      <Drawer.Screen name="Network" component={NetworkStreamScreen} options={{ title: "Network Stream" }} />
    </Drawer.Navigator>
  );
}
