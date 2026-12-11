import {
  TRAKT_API_BASE_URL,
  TRAKT_API_VERSION,
  TRAKT_CLIENT_ID,
} from '../config/trakt';

export type TraktMediaType = 'movie' | 'show';

export interface TraktIds {
  trakt?: number;
  slug?: string;
  imdb?: string | null;
  tmdb?: number | null;
}

export interface TraktImages {
  poster?: string[];
  fanart?: string[];
  logo?: string[];
}

export interface TraktMovie {
  title: string;
  year?: number | null;
  ids: TraktIds;
  images?: TraktImages;
  overview?: string | null;
  released?: string | null;
  runtime?: number | null;
  rating?: number | null;
  votes?: number | null;
  genres?: string[];
  certification?: string | null;
}

export interface TraktShow {
  title: string;
  year?: number | null;
  ids: TraktIds;
  images?: TraktImages;
  overview?: string | null;
  first_aired?: string | null;
  runtime?: number | null;
  rating?: number | null;
  votes?: number | null;
  genres?: string[];
  certification?: string | null;
}

export interface TraktTrendingItem<T> {
  watchers: number;
  [key: string]: unknown;
  [media: string]: unknown;
  // Trakt wraps the requested media object in a movie or show property.
  movie?: T;
  show?: T;
}

export interface TraktSearchResult<T> {
  type: TraktMediaType;
  score: number;
  movie?: T;
  show?: T;
  [key: string]: unknown;
}

export class TraktApiError extends Error {
  constructor(
    message: string,
    public readonly status: number,
    public readonly retryAfter?: string | null,
  ) {
    super(message);
    this.name = 'TraktApiError';
  }
}

const RESPONSE_CACHE_MS = 60_000;
const responseCache = new Map<string, { expiresAt: number; value: unknown }>();
const inFlightRequests = new Map<string, Promise<unknown>>();

async function traktGet<T>(
  path: string,
  params: Record<string, string | number | undefined> = {},
): Promise<T> {
  if (!TRAKT_CLIENT_ID) {
    throw new Error(
      'PAXI Movie is missing EXPO_PUBLIC_TRAKT_CLIENT_ID. Add your Trakt Client ID to the local .env file and restart Expo.',
    );
  }

  const url = new URL(path, TRAKT_API_BASE_URL);
  Object.entries(params).forEach(([key, value]) => {
    if (value !== undefined) url.searchParams.set(key, String(value));
  });
  const requestKey = url.toString();

  const cached = responseCache.get(requestKey);
  if (cached && cached.expiresAt > Date.now()) {
    return cached.value as T;
  }

  const pending = inFlightRequests.get(requestKey);
  if (pending) return (await pending) as T;

  const request = (async () => {
    const response = await fetch(requestKey, {
      method: 'GET',
      headers: {
        Accept: 'application/json',
        'trakt-api-version': TRAKT_API_VERSION,
        'trakt-api-key': TRAKT_CLIENT_ID,
      },
    });

    if (!response.ok) {
      const detail = await response.text().catch(() => '');
      throw new TraktApiError(
        detail || `Trakt request failed (${response.status}).`,
        response.status,
        response.headers.get('Retry-After'),
      );
    }

    const value = (await response.json()) as T;
    responseCache.set(requestKey, {
      value,
      expiresAt: Date.now() + RESPONSE_CACHE_MS,
    });
    return value;
  })();

  inFlightRequests.set(requestKey, request);
  try {
    return await request;
  } finally {
    inFlightRequests.delete(requestKey);
  }
}

export const traktApi = {
  trendingMovies: (page = 1, limit = 20) =>
    traktGet<TraktTrendingItem<TraktMovie>[]>('/movies/trending', {
      page,
      limit,
      extended: 'full',
    }),

  trendingShows: (page = 1, limit = 20) =>
    traktGet<TraktTrendingItem<TraktShow>[]>('/shows/trending', {
      page,
      limit,
      extended: 'full',
    }),

  popularMovies: (page = 1, limit = 20) =>
    traktGet<TraktMovie[]>('/movies/popular', { page, limit, extended: 'full' }),

  popularShows: (page = 1, limit = 20) =>
    traktGet<TraktShow[]>('/shows/popular', { page, limit, extended: 'full' }),

  searchMovies: (query: string, page = 1, limit = 20) =>
    traktGet<TraktSearchResult<TraktMovie>[]>('/search/movie', {
      query: query.trim(),
      page,
      limit,
      extended: 'full',
    }),

  searchShows: (query: string, page = 1, limit = 20) =>
    traktGet<TraktSearchResult<TraktShow>[]>('/search/show', {
      query: query.trim(),
      page,
      limit,
      extended: 'full',
    }),
};
