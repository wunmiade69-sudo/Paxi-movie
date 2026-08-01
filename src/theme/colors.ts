/**
 * PAXI color tokens.
 *
 * Rule of thumb: gold is a spotlight, not a wash. It's reserved for the
 * things the user acts on or that show progress/state — play buttons,
 * progress bars, the active tab, selected chips, premium badges,
 * sliders/toggles, and primary buttons. Everything else (backgrounds,
 * cards, body copy, inactive icons) stays dark/neutral so the gold reads
 * as premium instead of loud.
 */
export const colors = {
  // Surfaces
  background: "#0B0B0F",
  backgroundElevated: "#111116", // sheets/modals sit one step above background
  card: "#18181C",
  cardAlt: "#1E1E23", // hover/pressed card state, nested cards
  border: "#2A2A2E",

  // Text
  textPrimary: "#FFFFFF",
  textSecondary: "#A0A0A8",
  textTertiary: "#6B6B72",
  disabled: "#5A5A5E",

  // Brand
  gold: "#D4AF37",
  goldMuted: "#8A7332", // gold at low emphasis — e.g. an unselected but ownable state
  goldOnDark: "#E8C158", // slightly brighter gold for small text/icons on near-black

  // Semantic
  success: "#3FBF5F",
  warning: "#E8912D",
  error: "#E24C4C",

  // Utility
  overlay: "rgba(0,0,0,0.6)", // scrims behind sheets/gesture overlays
  white: "#FFFFFF",
  black: "#000000",
  transparent: "transparent",
} as const;

export type ColorToken = keyof typeof colors;
