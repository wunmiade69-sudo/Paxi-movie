import React, { useCallback, useEffect, useMemo, useState } from "react";
import {
  ActivityIndicator,
  Alert,
  FlatList,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from "react-native";
import { Ionicons } from "@expo/vector-icons";
import { colors, typography, spacing, radius } from "@/theme";
import PosterTile from "@/components/ui/PosterTile";
import SectionHeader from "@/components/ui/SectionHeader";
import { cacheTraktImage } from "@/services/traktImages";
import {
  traktApi,
  TraktIds,
  TraktMediaType,
  TraktMovie,
  TraktShow,
  TraktTrendingItem,
  TraktImages,
} from "@/services/trakt";

type DiscoverItem = {
  mediaType: TraktMediaType;
  title: string;
  year?: number | null;
  ids: TraktIds;
  images?: TraktImages;
  overview?: string | null;
  runtime?: number | null;
  rating?: number | null;
  genres?: string[];
  certification?: string | null;
  watchers?: number;
};

type Mode = "trending" | "search";

function toTrendingItems<T extends TraktMovie | TraktShow>(
  rows: TraktTrendingItem<T>[],
  mediaType: TraktMediaType,
): DiscoverItem[] {
  return rows.flatMap((row) => {
    const item = mediaType === "movie" ? row.movie : row.show;
    return item
      ? [{ ...item, mediaType, watchers: row.watchers }]
      : [];
  });
}

export default function ExploreScreen() {
  const [mediaType, setMediaType] = useState<TraktMediaType>("movie");
  const [query, setQuery] = useState("");
  const [items, setItems] = useState<DiscoverItem[]>([]);
  const [posterUris, setPosterUris] = useState<Record<string, string>>({});
  const [mode, setMode] = useState<Mode>("trending");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  const loadTrending = useCallback(async (kind: TraktMediaType) => {
    setLoading(true);
    setError("");
    setMode("trending");
    try {
      if (kind === "movie") {
        const rows = await traktApi.trendingMovies(1, 24);
        setItems(toTrendingItems(rows, "movie"));
      } else {
        const rows = await traktApi.trendingShows(1, 24);
        setItems(toTrendingItems(rows, "show"));
      }
    } catch (err) {
      setItems([]);
      setError(err instanceof Error ? err.message : "We couldn't load titles right now.");
    } finally {
      setLoading(false);
    }
  }, []);

  const search = useCallback(async () => {
    const term = query.trim();
    if (!term) {
      await loadTrending(mediaType);
      return;
    }

    setLoading(true);
    setError("");
    setMode("search");
    try {
      if (mediaType === "movie") {
        const rows = await traktApi.searchMovies(term, 1, 30);
        setItems(
          rows.flatMap((row) =>
            row.movie
              ? [{ ...row.movie, mediaType: "movie" as const }]
              : [],
          ),
        );
      } else {
        const rows = await traktApi.searchShows(term, 1, 30);
        setItems(
          rows.flatMap((row) =>
            row.show
              ? [{ ...row.show, mediaType: "show" as const }]
              : [],
          ),
        );
      }
    } catch (err) {
      setItems([]);
      setError(err instanceof Error ? err.message : "Search is temporarily unavailable.");
    } finally {
      setLoading(false);
    }
  }, [query, mediaType, loadTrending]);

  useEffect(() => {
    void loadTrending(mediaType);
  }, [mediaType, loadTrending]);

  useEffect(() => {
    let cancelled = false;
    const cachePosters = async () => {
      const entries = await Promise.all(items.slice(0, 24).map(async (item) => {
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
  }, [items]);

  const pageTitle = useMemo(
    () => mode === "search" ? `Search results for “${query.trim()}”` : mediaType === "movie" ? "Trending Movies" : "Trending TV Shows",
    [mode, query, mediaType],
  );

  const openMetadata = (item: DiscoverItem) => {
    Alert.alert(
      item.title,
      [
        item.mediaType === "movie" ? "Movie" : "TV Show",
        item.year ? String(item.year) : "",
        typeof item.rating === "number" ? `Trakt rating ${item.rating.toFixed(1)}/10` : "",
        item.runtime ? `${item.runtime} min` : "",
        item.certification ?? "",
        typeof item.watchers === "number" ? `${item.watchers.toLocaleString()} watching on Trakt` : "",
        item.genres?.length ? item.genres.join(", ") : "",
        item.overview ?? "",
      ].filter(Boolean).join(" · "),
      [
        { text: "Close", style: "cancel" },
        {
          text: "About discovery",
          onPress: () =>
            Alert.alert(
              "Discovery information",
              "This is Trakt catalogue information only. PAXI will show a Watch option only when it has verified streaming rights for this title.",
            ),
        },
      ],
    );
  };

  return (
    <View style={styles.container}>
      <ScrollView
        keyboardShouldPersistTaps="handled"
        contentContainerStyle={styles.content}
      >
        <View style={styles.heading}>
          <Text style={styles.eyebrow}>FIND YOUR NEXT WATCH</Text>
          <Text style={styles.title}>Explore</Text>
          <Text style={styles.description}>
            Discover trending movies and TV shows from the PAXI catalogue.
          </Text>
        </View>

        <View style={styles.searchRow}>
          <Ionicons name="search" size={19} color={colors.textTertiary} />
          <TextInput
            value={query}
            onChangeText={setQuery}
            onSubmitEditing={() => void search()}
            returnKeyType="search"
            placeholder={mediaType === "movie" ? "Search movies..." : "Search TV shows..."}
            placeholderTextColor={colors.textTertiary}
            style={styles.searchInput}
            accessibilityLabel="Search movies and TV shows"
          />
          {query.length > 0 ? (
            <Pressable onPress={() => setQuery("")} hitSlop={8}>
              <Ionicons name="close-circle" size={19} color={colors.textTertiary} />
            </Pressable>
          ) : null}
          <Pressable onPress={() => void search()} style={styles.searchButton}>
            <Text style={styles.searchButtonText}>Search</Text>
          </Pressable>
        </View>

        <View style={styles.segmentRow}>
          <Pressable
            accessibilityRole="button"
            accessibilityState={{ selected: mediaType === "movie" }}
            onPress={() => setMediaType("movie")}
            style={[styles.segment, mediaType === "movie" && styles.segmentActive]}
          >
            <Text style={[styles.segmentText, mediaType === "movie" && styles.segmentTextActive]}>
              Movies
            </Text>
          </Pressable>
          <Pressable
            accessibilityRole="button"
            accessibilityState={{ selected: mediaType === "show" }}
            onPress={() => setMediaType("show")}
            style={[styles.segment, mediaType === "show" && styles.segmentActive]}
          >
            <Text style={[styles.segmentText, mediaType === "show" && styles.segmentTextActive]}>
              TV Shows
            </Text>
          </Pressable>
        </View>

        <SectionHeader title={pageTitle} />
        {loading ? (
          <View style={styles.feedback}>
            <ActivityIndicator color={colors.gold} />
            <Text style={styles.feedbackText}>Finding titles for you...</Text>
          </View>
        ) : error ? (
          <View style={styles.errorCard}>
            <Ionicons name="cloud-offline-outline" size={24} color={colors.gold} />
            <Text style={styles.errorTitle}>Catalogue unavailable</Text>
            <Text style={styles.errorText}>{error}</Text>
            <Pressable onPress={() => void (mode === "search" ? search() : loadTrending(mediaType))}>
              <Text style={styles.retry}>Try again</Text>
            </Pressable>
          </View>
        ) : items.length === 0 ? (
          <View style={styles.feedback}>
            <Text style={styles.feedbackText}>No titles found. Try another search.</Text>
          </View>
        ) : (
          <>
            <FlatList
              data={items}
              keyExtractor={(item) => `${item.mediaType}-${item.ids.trakt ?? item.ids.slug ?? item.title}`}
              numColumns={3}
              scrollEnabled={false}
              columnWrapperStyle={styles.gridRow}
              contentContainerStyle={styles.grid}
              renderItem={({ item }) => (
                <PosterTile
                  title={item.title}
                  imageUri={posterUris[String(item.ids.trakt ?? item.ids.slug ?? item.title)]}
                  subtitle={item.year ? `${item.year}${typeof item.rating === "number" ? ` · Trakt ${item.rating.toFixed(1)}` : ""}` : item.mediaType === "movie" ? "Movie" : "TV Show"}
                  badge={mode === "trending" ? "TRENDING" : undefined}
                  onPress={() => openMetadata(item)}
                />
              )}
            />
            <Text style={styles.disclaimer}>
              Trakt provides discovery metadata, not movie streams or viewing rights.
            </Text>
          </>
        )}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.background },
  content: { paddingBottom: spacing.xxl },
  heading: { paddingHorizontal: spacing.lg, paddingTop: spacing.xl, paddingBottom: spacing.md },
  eyebrow: { ...typography.micro, color: colors.gold, letterSpacing: 1.3 },
  title: { ...typography.h1, color: colors.textPrimary, marginTop: spacing.xs },
  description: { ...typography.body, color: colors.textSecondary, marginTop: spacing.xs },
  searchRow: {
    marginHorizontal: spacing.lg,
    marginTop: spacing.md,
    marginBottom: spacing.md,
    flexDirection: "row",
    alignItems: "center",
    gap: spacing.sm,
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: radius.lg,
    backgroundColor: colors.backgroundElevated,
    paddingHorizontal: spacing.md,
    minHeight: 50,
  },
  searchInput: { flex: 1, color: colors.textPrimary, ...typography.body, paddingVertical: spacing.sm },
  searchButton: { backgroundColor: colors.gold, borderRadius: radius.md, paddingHorizontal: spacing.md, paddingVertical: spacing.sm },
  searchButtonText: { ...typography.captionStrong, color: colors.background },
  segmentRow: { flexDirection: "row", gap: spacing.sm, paddingHorizontal: spacing.lg, marginBottom: spacing.xl },
  segment: { flex: 1, borderRadius: radius.md, borderWidth: 1, borderColor: colors.border, paddingVertical: spacing.sm, alignItems: "center" },
  segmentActive: { backgroundColor: colors.card, borderColor: colors.gold },
  segmentText: { ...typography.captionStrong, color: colors.textSecondary },
  segmentTextActive: { color: colors.gold },
  feedback: { minHeight: 150, alignItems: "center", justifyContent: "center", gap: spacing.sm, paddingHorizontal: spacing.lg },
  feedbackText: { ...typography.body, color: colors.textSecondary, textAlign: "center" },
  errorCard: { marginHorizontal: spacing.lg, padding: spacing.lg, borderWidth: 1, borderColor: colors.border, borderRadius: radius.lg, alignItems: "center", gap: spacing.sm },
  errorTitle: { ...typography.h3, color: colors.textPrimary },
  errorText: { ...typography.caption, color: colors.textSecondary, textAlign: "center" },
  retry: { ...typography.captionStrong, color: colors.gold, padding: spacing.sm },
  grid: { paddingBottom: spacing.lg },
  gridRow: { paddingHorizontal: spacing.lg, gap: spacing.md, marginBottom: spacing.lg },
  disclaimer: { ...typography.micro, color: colors.textTertiary, textAlign: "center", paddingHorizontal: spacing.xl, marginTop: spacing.md },
});
