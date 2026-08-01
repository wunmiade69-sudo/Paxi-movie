import { Platform } from "react-native";

/**
 * System font for now (no extra asset loading / bundle weight). If we want
 * a more distinctive display face later (e.g. a condensed grotesk for
 * titles), swap `family.display` here once the font is loaded via
 * expo-font — nothing downstream needs to change.
 */
const family = {
  display: Platform.select({ ios: "System", android: "sans-serif-medium", default: "System" }),
  body: Platform.select({ ios: "System", android: "sans-serif", default: "System" }),
};

export const typography = {
  family,

  // Screen / section titles ("Home", "Continue Watching")
  h1: { fontFamily: family.display, fontSize: 28, fontWeight: "700" as const, letterSpacing: 0.2 },
  h2: { fontFamily: family.display, fontSize: 22, fontWeight: "700" as const, letterSpacing: 0.2 },
  h3: { fontFamily: family.display, fontSize: 18, fontWeight: "600" as const, letterSpacing: 0.1 },

  // Body text
  body: { fontFamily: family.body, fontSize: 15, fontWeight: "400" as const },
  bodyStrong: { fontFamily: family.body, fontSize: 15, fontWeight: "600" as const },

  // Supporting text (durations, timestamps, helper copy)
  caption: { fontFamily: family.body, fontSize: 13, fontWeight: "400" as const },
  captionStrong: { fontFamily: family.body, fontSize: 13, fontWeight: "600" as const },

  // Buttons / labels
  label: { fontFamily: family.body, fontSize: 14, fontWeight: "600" as const, letterSpacing: 0.3 },

  // Tiny meta (badges, tab labels)
  micro: { fontFamily: family.body, fontSize: 11, fontWeight: "600" as const, letterSpacing: 0.4 },
} as const;
