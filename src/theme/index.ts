import { colors } from "./colors";
import { typography } from "./typography";
import { spacing, radius, elevation } from "./metrics";

export { colors, typography, spacing, radius, elevation };

export const theme = { colors, typography, spacing, radius, elevation };
export type Theme = typeof theme;
