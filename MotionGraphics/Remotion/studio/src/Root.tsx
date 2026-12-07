import React from "react";
import { Composition } from "remotion";
import { FORMATS } from "./theme";
import { BarChart, BarChartProps } from "./templates/BarChart";
import { LineChart, LineChartProps } from "./templates/LineChart";

// Each template is registered in 4 formats: <Template>-<format>.
// Render: npx remotion render <id> out.mp4 --props='{"title":"..."}'
const barDefaults: BarChartProps = {
  title: "Most used languages",
  subtitle: "Example — swap in your own data with --props",
  unit: "%",
  data: [
    { label: "JavaScript", value: 62 }, { label: "Python", value: 51 }, { label: "SQL", value: 48 },
    { label: "TypeScript", value: 38 }, { label: "Java", value: 30 },
  ],
};
const lineDefaults: LineChartProps = {
  title: "Monthly active users",
  unit: "k",
  labels: ["Jan", "Feb", "Mar", "Apr", "May", "Jun"],
  series: [
    { name: "Product A", values: [12, 18, 25, 31, 42, 55] },
    { name: "Product B", values: [20, 22, 21, 27, 30, 33] },
  ],
};

export const RemotionRoot: React.FC = () => (
  <>
    {Object.entries(FORMATS).map(([fmt, size]) => (
      <React.Fragment key={fmt}>
        <Composition id={`BarChart-${fmt}`} component={BarChart} durationInFrames={180} fps={30} {...size} defaultProps={barDefaults} />
        <Composition id={`LineChart-${fmt}`} component={LineChart} durationInFrames={180} fps={30} {...size} defaultProps={lineDefaults} />
      </React.Fragment>
    ))}
  </>
);
