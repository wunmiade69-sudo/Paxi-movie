/**
 * Trakt public metadata configuration.
 * Client IDs are public app identifiers. Never add a Client Secret to the mobile app.
 */
export const TRAKT_CLIENT_ID =
  process.env.EXPO_PUBLIC_TRAKT_CLIENT_ID ?? 'oDcMZjLyJy-goy9mOZz33MROlZDpSYDCNayPgKBz5aM';

export const TRAKT_API_BASE_URL = 'https://api.trakt.tv';
export const TRAKT_API_VERSION = '2';
