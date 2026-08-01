import { VideoItem } from "@/types";

export type Category = "movies" | "tv" | "anime" | "home" | "other";

export const CATEGORY_LABELS: Record<Category, string> = {
  movies: "Movies",
  tv: "TV Shows",
  anime: "Anime",
  home: "Home Videos",
  other: "Other",
};

/**
 * Rule-based categorization from filename + duration only — there's no
 * on-device ML model here (that would be unnecessary weight/battery cost
 * for what filename/duration heuristics already do well). It also means
 * this only sees what MediaLibrary gives us per-asset: filename and
 * duration, not folder path, so "Anime" detection is filename-only for now
 * (e.g. no folder named "Anime" to check against yet — that needs
 * MediaLibrary.getAlbumsAsync(), a follow-up).
 *
 * This is intentionally guessable and overridable: wrong calls should be
 * cheap to fix by hand once the UI has a "move to..." action, not something
 * the user has to fight with.
 */
export function categorize(video: VideoItem): Category {
  const name = video.filename.toLowerCase();

  const tvPattern = /\bs\d{1,2}e\d{1,3}\b|\bseason\s?\d+\b|\bep(isode)?\s?\d{1,3}\b/;
  const animePattern = /\banime\b|\[(sub|dub)\]|\bsubbed\b|\bdubbed\b/;
  const homeVideoPattern = /^(img|vid|video|dcim|movie)[-_]?\d{3,}|whatsapp|snapchat/;

  if (animePattern.test(name)) return "anime";
  if (tvPattern.test(name)) return "tv";
  if (homeVideoPattern.test(name) || video.durationSec < 60) return "home";
  if (video.durationSec >= 40 * 60) return "movies";
  return "other";
}
