/**
 * Trakt public metadata configuration.
 * This identifier is public by design; never put a Client Secret in the mobile app.
 */
export const TRAKT_CLIENT_ID =
  process.env.EXPO_PUBLIC_TRAKT_CLIENT_ID ?? '';

export const TRAKT_API_BASE_URL = 'https://api.trakt.tv';
export const TRAKT_API_VERSION = '2';
