import React from "react";
import { View } from "react-native";
import { createBottomTabNavigator, BottomTabBar } from "@react-navigation/bottom-tabs";
import { Ionicons } from "@expo/vector-icons";
import HomeScreen from "@/screens/HomeScreen";
import ExploreScreen from "@/screens/ExploreScreen";
import LibraryScreen from "@/screens/LibraryScreen";
import PlaylistScreen from "@/screens/PlaylistScreen";
import DownloadsScreen from "@/screens/DownloadsScreen";
import SettingsScreen from "@/screens/SettingsScreen";
import MiniPlayerBar from "@/components/MiniPlayerBar";
import { colors } from "@/theme";

export type MainTabParamList = {
  Home: undefined;
  Explore: undefined;
  Library: undefined;
  Playlist: undefined;
  Downloads: undefined;
  Settings: undefined;
};

const Tab = createBottomTabNavigator<MainTabParamList>();

const ICONS: Record<keyof MainTabParamList, keyof typeof Ionicons.glyphMap> = {
  Home: "home",
  Explore: "search",
  Library: "albums",
  Playlist: "list",
  Downloads: "download",
  Settings: "settings",
};

export default function MainTabs() {
  return (
    <Tab.Navigator
      screenOptions={({ route }) => ({
        headerShown: false,
        tabBarActiveTintColor: colors.gold,
        tabBarInactiveTintColor: colors.textTertiary,
        tabBarStyle: { backgroundColor: colors.backgroundElevated, borderTopColor: colors.border },
        tabBarIcon: ({ color, size, focused }) => {
          const name = ICONS[route.name as keyof MainTabParamList];
          return <Ionicons name={focused ? name : (`${name}-outline` as any)} size={size} color={color} />;
        },
      })}
      // Custom tabBar so the now-playing strip sits directly above the tabs,
      // the way a streaming app's mini player does.
      tabBar={(props) => (
        <View>
          <MiniPlayerBar />
          <BottomTabBar {...props} />
        </View>
      )}
    >
      <Tab.Screen name="Home" component={HomeScreen} />
      <Tab.Screen name="Explore" component={ExploreScreen} />
      <Tab.Screen name="Library" component={LibraryScreen} />
      <Tab.Screen name="Playlist" component={PlaylistScreen} />
      <Tab.Screen name="Downloads" component={DownloadsScreen} />
      <Tab.Screen name="Settings" component={SettingsScreen} />
    </Tab.Navigator>
  );
}
