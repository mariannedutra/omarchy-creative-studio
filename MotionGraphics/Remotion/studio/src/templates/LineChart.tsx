import React from "react";
import { AbsoluteFill, interpolate, spring, useCurrentFrame, useVideoConfig, Easing } from "remotion";
import { theme } from "../theme";

export type LineChartProps = {
  title: string;
  unit?: string;
  labels: string[];
  series: { name: string; values: number[] }[];
  transparent?: boolean;
};

// Animated line chart: axes, grid, lines drawing in and a legend.
export const LineChart: React.FC<LineChartProps> = ({ title, unit = "", labels, series, transparent }) => {
  const frame = useCurrentFrame();
  const { fps, width, height, durationInFrames } = useVideoConfig();
  const vmin = Math.min(width, height) / 100;
  const W = width * 0.8, H = height * (width > height ? 0.55 : 0.45);
  const all = series.flatMap((s) => s.values);
  const max = Math.max(...all) * 1.1, min = Math.min(0, ...all);
  const x = (i: number) => (i / (labels.length - 1)) * W;
  const y = (v: number) => H - ((v - min) / (max - min)) * H;
  const draw = interpolate(frame, [15, 15 + fps * 2.5], [0, 1], { extrapolateLeft: "clamp", extrapolateRight: "clamp", easing: Easing.inOut(Easing.cubic) });
  const out = interpolate(frame, [durationInFrames - 15, durationInFrames], [1, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" });
  const titleIn = spring({ frame, fps, config: { damping: 200 } });
  const ticks = 4;

  return (
    <AbsoluteFill style={{ background: transparent ? "transparent" : theme.bg, fontFamily: theme.font, color: theme.ink,
      alignItems: "center", justifyContent: "center", gap: 4 * vmin, opacity: out }}>
      <div style={{ fontSize: 6 * vmin, fontWeight: 900, opacity: titleIn, width: W }}>{title}</div>
      <svg width={W} height={H + 6 * vmin} style={{ overflow: "visible" }}>
        {Array.from({ length: ticks + 1 }, (_, t) => {
          const v = min + ((max - min) * t) / ticks;
          return (
            <g key={t} opacity={titleIn}>
              <line x1={0} x2={W} y1={y(v)} y2={y(v)} stroke={theme.grid} strokeWidth={2} />
              <text x={-1.5 * vmin} y={y(v) + vmin} fill={theme.muted} fontSize={2.4 * vmin} textAnchor="end">{Math.round(v)}{unit}</text>
            </g>
          );
        })}
        {labels.map((l, i) => (
          <text key={l} x={x(i)} y={H + 5 * vmin} fill={theme.muted} fontSize={2.4 * vmin} textAnchor="middle" opacity={titleIn}>{l}</text>
        ))}
        {series.map((s, si) => {
          const d = s.values.map((v, i) => `${i ? "L" : "M"}${x(i)},${y(v)}`).join(" ");
          const color = theme.series[si % theme.series.length];
          const lastI = Math.min(s.values.length - 1, Math.floor(draw * (s.values.length - 1)));
          return (
            <g key={s.name}>
              <path d={d} fill="none" stroke={color} strokeWidth={0.8 * vmin} strokeLinecap="round" strokeLinejoin="round"
                pathLength={1} strokeDasharray={1} strokeDashoffset={1 - draw} />
              <circle cx={x(lastI)} cy={y(s.values[lastI])} r={1.2 * vmin} fill={color} opacity={draw > 0 ? 1 : 0} />
            </g>
          );
        })}
      </svg>
      <div style={{ display: "flex", gap: 4 * vmin, fontSize: 3 * vmin, opacity: draw }}>
        {series.map((s, si) => (
          <div key={s.name} style={{ display: "flex", alignItems: "center", gap: vmin }}>
            <div style={{ width: 2.4 * vmin, height: 2.4 * vmin, borderRadius: "50%", background: theme.series[si % theme.series.length] }} />
            {s.name}
          </div>
        ))}
      </div>
    </AbsoluteFill>
  );
};
