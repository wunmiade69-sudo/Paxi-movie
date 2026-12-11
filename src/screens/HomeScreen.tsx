import React, { useCallback, useEffect, useMemo, useState } from "react";
import { View, Text, ScrollView, FlatList, StyleSheet, Pressable, RefreshControl, Alert } from "react-native";
import { useNavigation, DrawerActions } from "@react-navigation/native";
import { Ionicons } from "@expo/vector-icons";
import { scanLibrary } from "@/services/library";
import { useLibraryStore } from "@/store/libraryStore";
import { usePlayerStore } from "@/store/playerStore";
import { useProgressStore } from "@/store/progressStore";
import { useThumbnails } from "@/hooks/useThumbnails";
import { VideoItem } from "@/types";
import { traktApi, TraktMovie, TraktShow, TraktTrendingItem } from "@/services/trakt";
import { cacheTraktImage } from "@/services/traktImages";
import { colors, typography, spacing } from "@/theme";
import SectionHeader from "@/components/ui/SectionHeader";
import PosterTile from "@/components/ui/PosterTile";
import EmptyState from "@/components/ui/EmptyState";
import Chip from "@/components/ui/Chip";

const CATEGORIES = [
  { key: "movies", label: "Movies", icon: "film" as const },
  { key: "tv", label: "TV Shows", icon: "tv" as const },
  { key: "anime", label: "Anime", icon: "sparkles" as const },
  { key: "folders", label: "Folders", icon: "folder" as const },
];

function formatDuration(sec: number) {
  const total = Math.round(sec);
  const h = Math.floor(total / 3600);
  const m = Math.floor((total % 3600) / 60);
  return h > 0 ? `${h}h ${m}m` : `${m}m`;
}

export default function HomeScreen() {
  const navigation = useNavigation<any>();
  const { videos, setVideos, loading, setLoading, hydrate: hydrateLibrary, isPrivate } = useLibraryStore();
  const setQueue = usePlayerStore((s) => s.setQueue);
  const { hydrate: hydrateProgress, continueWatching } = useProgressStore();
  const { thumbs, load } = useThumbnails();
  const [trendingMovies, setTrendingMovies] = useState<TraktTrendingItem<TraktMovie>[]>([]);
  const [trendingShows, setTrendingShows] = useState<TraktTrendingItem<TraktShow>[]>([]);
  const [posterUris, setPosterUris] = useState<Record<string, string>>({});

  const loadTrending = useCallback(async () => {
    const [movies, shows] = await Promise.allSettled([
      traktApi.trendingMovies(1, 10),
      traktApi.trendingShows(1, 10),
    ]);
    setTrendingMovies(movies.status === "fulfilled" ? movies.value : []);
    setTrendingShows(shows.status === "fulfilled" ? shows.value : []);
  }, []);

  useEffect(() => {
    let cancelled = false;
    const cachePosters = async () => {
      const rows = [
        ...trendingMovies.flatMap((entry) => entry.movie ? [entry.movie] : []),
        ...trendingShows.flatMap((entry) => entry.show ? [entry.show] : []),
      ];
      const entries = await Promise.all(rows.map(async (item) => {
        const key = String(item.ids.trakt ?? item.ids.slug ?? item.title);
        const uri = await cacheTraktImage(item.images?.poster);
        return uri ? [key, uri] as const : null;
      }));
      if (!cancelled) {
        setPosterUris((current) => ({
          ...current,
          ...Object.fromEntries(entries.filter((entry): entry is readonly [string, string] => entry !== null)),
        }));
      }
    };
    void cachePosters();
    return () => { cancelled = true; };
  }, [trendingMovies, trendingShows]);

  const refresh = useCallback(async () => {
    setLoading(true);
    try {
      const items = await scanLibrary();
      setVideos(items);
    } catch (error) {
      console.warn("PAXI library refresh failed:", error);
    }
    try {
      await loadTrending();
    } finally {
      setLoading(false);
    }
  }, [loadTrending, setLoading, setVideos]);

  useEffect(() => {
    hydrateLibrary();
    hydrateProgress();
    void refresh();
  }, [hydrateLibrary, hydrateProgress, refresh]);

  const byId = useMemo(() => {
    const map: Record<string, VideoItem> = {};
    for (const v of videos) map[v.id] = v;
    return map;
  }, [videos]);

  const continueList: { entry: ReturnType<typeof continueWatching>[number]; video: VideoItem }[] = [];
  for (const entry of continueWatching()) {
    const video = byId[entry.id];
    if (video && !isPrivate(video.id)) continueList.push({ entry, video });
    if (continueList.length >= 10) break;
  }

  const recentlyAdded = useMemo(
    () => [...videos].filter((v) => !isPrivate(v.id)).sort((a, b) => b.addedAt - a.addedAt).slice(0, 10),
    [videos, isPrivate]
  );

  const play = (queue: VideoItem[], index: number) => {
    setQueue(queue, index);
    navigation.navigate("Player");
  };

  const showEmpty = !loading && videos.length === 0;

  return (
    <View style={styles.container}>
      <ScrollView
        refreshControl={<RefreshControl refreshing={loading} onRefresh={refresh} tintColor={colors.gold} />}
        contentContainerStyle={{ paddingBottom: spacing.xxl }}
      >
        <View style={styles.header}>
          <Pressable onPress={() => navigation.dispatch(DrawerActions.openDrawer())} hitSlop={12}>
            <Ionicons name="menu" size={26} color={colors.textPrimary} />
          </Pressable>
          <Text style={styles.greeting}>👋 Welcome back</Text>
          <View style={{ width: 26 }} />
        </View>

        {trendingMovies.length > 0 && (
          <View style={{ marginTop: spacing.xl }}>
            <SectionHeader title="Trending Movies" onSeeAll={() => navigation.navigate("Explore")} />
            <FlatList
              horizontal
              showsHorizontalScrollIndicator={false}
              data={trendingMovies.filter((row) => Boolean(row.movie))}
              keyExtractor={(row) => String(row.movie?.ids.trakt ?? row.movie?.ids.slug ?? row.movie?.title)}
              contentContainerStyle={{ paddingHorizontal: spacing.lg, gap: spacing.md }}
              renderItem={({ item }) => {
                const movie = item.movie!;
                return (
                  <PosterTile
                    title={movie.title}
                    imageUri={posterUris[String(movie.ids.trakt ?? movie.ids.slug ?? movie.title)]}
                    subtitle={movie.year ? `${movie.year}${typeof movie.rating === "number" ? ` · Trakt ${movie.rating.toFixed(1)}` : ""}` : "Movie"}
                    badge="TRENDING"
                    onPress={() => Alert.alert(
                      movie.title,
                      `Movie discovery metadata from Trakt${movie.year ? ` · ${movie.year}` : ""}. PAXI will only offer playback when streaming rights are verified.`,
                    )}
                  />
                );
              }}
            />
          </View>
        )}

        {trendingShows.length > 0 && (
          <View style={{ marginTop: spacing.xl }}>
            <SectionHeader title="Trending TV Shows" onSeeAll={() => navigation.navigate("Explore")} />
            <FlatList
              horizontal
              showsHorizontalScrollIndicator={false}
              data={trendingShows.filter((row) => Boolean(row.show))}
              keyExtractor={(row) => String(row.show?.ids.trakt ?? row.show?.ids.slug ?? row.show?.title)}
              contentContainerStyle={{ paddingHorizontal: spacing.lg, gap: spacing.md }}
              renderItem={({ item }) => {
                const show = item.show!;
                return (
                  <PosterTile
                    title={show.title}
                    imageUri={posterUris[String(show.ids.trakt ?? show.ids.slug ?? show.title)]}
                    subtitle={show.year ? `${show.year}${typeof show.rating === "number" ? ` · Trakt ${show.rating.toFixed(1)}` : ""}` : "TV Show"}
                    badge="TRENDING"
                    onPress={() => Alert.alert(
                      show.title,
                      `TV show discovery metadata from Trakt${show.year ? ` · ${show.year}` : ""}. PAXI will only offer playback when streaming rights are verified.`,
                    )}
                  />
                );
              }}
            />
          </View>
        )}

        {showEmpty ? (
          <EmptyState
            title="Your local library is empty"
            message="Explore trending movies and TV shows, or add videos from your device to your library."
          />
        ) : (
          <>
            {continueList.length > 0 && (
              <View style={{ marginTop: spacing.lg }}>
                <SectionHeader title="Continue Watching" onSeeAll={() => navigation.navigate("ContinueWatching")} />
                <FlatList
                  horizontal
                  showsHorizontalScrollIndicator={false}
                  data={continueList}
                  keyExtractor={(x) => x.video.id}
                  contentContainerStyle={{ paddingHorizontal: spacing.lg, gap: spacing.md }}
                  renderItem={({ item }) => {
                    load(item.video);
                    const idx = videos.findIndex((v) => v.id === item.video.id);
                    return (
                      <PosterTile
                        title={item.video.filename}
                        subtitle={`${formatDuration(Math.max(0, item.entry.durationSec - item.entry.positionSec))} left`}
                        imageUri={thumbs[item.video.id]}
                        orientation="landscape"
                        progress={item.entry.positionSec / item.entry.durationSec}
                        onPress={() => play(videos, idx)}
                      />
                    );
                  }}
                />
              </View>
            )}

            <View style={{ marginTop: spacing.xl }}>
              <SectionHeader title="Recently Added" onSeeAll={() => navigation.navigate("Library")} />
              <FlatList
                horizontal
                showsHorizontalScrollIndicator={false}
                data={recentlyAdded}
                keyExtractor={(v) => v.id}
                contentContainerStyle={{ paddingHorizontal: spacing.lg, gap: spacing.md }}
                renderItem={({ item }) => {
                  load(item);
                  const idx = videos.findIndex((v) => v.id === item.id);
                  return (
                    <PosterTile
                      title={item.filename}
                      subtitle={formatDuration(item.durationSec)}
                      imageUri={thumbs[item.id]}
                      orientation="portrait"
                      onPress={() => play(videos, idx)}
                    />
                  );
                }}
              />
            </View>

            <View style={{ marginTop: spacing.xl, paddingHorizontal: spacing.lg }}>
              <SectionHeader title="Collections" />
              <View style={styles.categoryGrid}>
                <Chip label="Favorites" icon={<Ionicons name="heart" size={16} color={colors.gold} />} onPress={() => navigation.navigate("Favorites")} />
                <Chip label="Recently Watched" icon={<Ionicons name="time" size={16} color={colors.gold} />} onPress={() => navigation.navigate("RecentlyWatched")} />
                <Chip label="Downloads" icon={<Ionicons name="download" size={16} color={colors.gold} />} onPress={() => navigation.navigate("Downloads")} />
                <Chip label="Pinned" icon={<Ionicons name="pin" size={16} color={colors.gold} />} onPress={() => navigation.navigate("Pinned")} />
              </View>
            </View>

            <View style={{ marginTop: spacing.xl, paddingHorizontal: spacing.lg }}>
              <SectionHeader title="Browse" />
              <View style={styles.categoryGrid}>
                {CATEGORIES.map((cat) => (
                  <Chip
                    key={cat.key}
                    label={cat.label}
                    icon={<Ionicons name={cat.icon} size={16} color={colors.gold} />}
                    onPress={() =>
                      cat.key === "folders"
                        ? navigation.navigate("Folders")
                        : navigation.navigate("Library", { category: cat.key })
                    }
                  />
                ))}
              </View>
            </View>
          </>
        )}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.background },
  header: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    paddingHorizontal: spacing.lg,
    paddingTop: spacing.lg,
  },
  greeting: { ...typography.h2, color: colors.textPrimary },
  categoryGrid: {
    flexDirection: "row",
    flexWrap: "wrap",
    gap: spacing.sm,
  },
});
