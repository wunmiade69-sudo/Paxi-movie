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

export interface TraktMovie {
  title: string;
  year?: number | null;
  ids: TraktIds;
}

export interface TraktShow {
  title: string;
  year?: number | null;
  ids: TraktIds;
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
  movie?: TraktMovie;
  show?: TraktShow;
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

  const response = await fetch(url.toString(), {
    method: 'GET',
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/json',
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

  return (await response.json()) as T;
}

export const traktApi = {
  trendingMovies: (page = 1, limit = 20) =>
    traktGet<TraktTrendingItem<TraktMovie>[]>('/movies/trending', {
      page,
      limit,
    }),

  trendingShows: (page = 1, limit = 20) =>
    traktGet<TraktTrendingItem<TraktShow>[]>('/shows/trending', {
      page,
      limit,
    }),

  popularMovies: (page = 1, limit = 20) =>
    traktGet<TraktMovie[]>('/movies/popular', { page, limit }),

  popularShows: (page = 1, limit = 20) =>
    traktGet<TraktShow[]>('/shows/popular', { page, limit }),

  searchMovies: (query: string, page = 1, limit = 20) =>
    traktGet<TraktSearchResult<TraktMovie>[]>('/search/movie', {
      query: query.trim(),
      page,
      limit,
    }),

  searchShows: (query: string, page = 1, limit = 20) =>
    traktGet<TraktSearchResult<TraktShow>[]>('/search/show', {
      query: query.trim(),
      page,
      limit,
    }),
};
