import React from "react";
import { AbsoluteFill, interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { theme } from "../theme";

export type BarChartProps = {
  title: string;
  subtitle?: string;
  unit?: string;
  data: { label: string; value: number }[];
  transparent?: boolean;
};

// Data visualization: animated horizontal bars with counting values.
export const BarChart: React.FC<BarChartProps> = ({ title, subtitle, unit = "", data, transparent }) => {
  const frame = useCurrentFrame();
  const { fps, width, height, durationInFrames } = useVideoConfig();
  // in vertical formats everything grows 40% to fill the screen
  const vmin = (Math.min(width, height) / 100) * (height > width ? 1.4 : 1);
  const max = Math.max(...data.map((d) => d.value));
  const out = interpolate(frame, [durationInFrames - 15, durationInFrames], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  const titleIn = spring({ frame, fps, config: { damping: 200 } });

  return (
    <AbsoluteFill style={{ background: transparent ? "transparent" : theme.bg, fontFamily: theme.font, color: theme.ink,
      padding: `${8 * vmin}px ${9 * vmin}px`, opacity: out, justifyContent: "center", gap: 4 * vmin }}>
      <div style={{ opacity: titleIn, transform: `translateY(${(1 - titleIn) * -3 * vmin}px)` }}>
        <div style={{ fontSize: 6.5 * vmin, fontWeight: 900, letterSpacing: "-0.03em" }}>{title}</div>
        {subtitle ? <div style={{ fontSize: 3 * vmin, color: theme.muted, marginTop: vmin }}>{subtitle}</div> : null}
      </div>
      <div style={{ display: "flex", flexDirection: "column", gap: 2.4 * vmin }}>
        {data.map((d, i) => {
          const p = spring({ frame: frame - 12 - i * 6, fps, config: { damping: 18, mass: 0.8 } });
          const color = theme.series[i % theme.series.length];
          return (
            <div key={d.label} style={{ display: "grid", gridTemplateColumns: `${22 * vmin}px 1fr`, alignItems: "center", gap: 2 * vmin }}>
              <div style={{ fontSize: 3.2 * vmin, color: theme.muted, textAlign: "right", opacity: Math.min(1, p * 2) }}>{d.label}</div>
              <div style={{ display: "flex", alignItems: "center", gap: 1.6 * vmin }}>
                <div style={{ height: 5 * vmin, width: `${(d.value / max) * 80 * p}%`, background: color, borderRadius: vmin }} />
                <div style={{ fontSize: 3.4 * vmin, fontWeight: 800, opacity: p, fontVariantNumeric: "tabular-nums" }}>
                  {Math.round(d.value * p).toLocaleString("pt-BR")}{unit}
                </div>
              </div>
            </div>
          );
        })}
      </div>
    </AbsoluteFill>
  );
};
