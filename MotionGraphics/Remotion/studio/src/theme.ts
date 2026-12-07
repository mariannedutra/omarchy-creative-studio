// BRAND — palette and fonts shared by the Remotion templates (change them here).
export const theme = {
  bg: "#0b0d12",
  ink: "#f4f5f8",
  muted: "#9aa3b5",
  grid: "rgba(255,255,255,0.10)",
  accent: "#7c5cff",
  accent2: "#22d3a6",
  series: ["#7c5cff", "#22d3a6", "#f5a524", "#f25f7a", "#4cc3ff"],
  font: '"Roboto", "Noto Sans", sans-serif',
};

// Creative Studio standard formats
export const FORMATS = {
  landscape: { width: 1920, height: 1080 },
  portrait: { width: 1080, height: 1920 },
  square: { width: 1080, height: 1080 },
  uhd: { width: 3840, height: 2160 },
} as const;
export type FormatName = keyof typeof FORMATS;
