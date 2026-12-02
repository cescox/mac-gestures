// Read by the inline script in `Site.astro` before first paint; both must use this key.
export const THEME_KEY = "theme";

export const THEMES = ["system", "light", "dark"] as const;

export type Theme = (typeof THEMES)[number];
