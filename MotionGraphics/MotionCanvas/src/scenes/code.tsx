// Code snippet animation: Motion Canvas's strength (transitions between versions of the code).
import {Code, LezerHighlighter, lines, makeScene2D, Txt} from '@motion-canvas/2d';
import {createRef, waitFor, all} from '@motion-canvas/core';
import {parser} from '@lezer/javascript';

Code.defaultHighlighter = new LezerHighlighter(parser);

// BRAND
const BG = '#0b0d12', INK = '#f4f5f8', ACCENT = '#22d3a6';

export default makeScene2D(function* (view) {
  view.fill(BG);
  const code = createRef<Code>();
  const caption = createRef<Txt>();
  view.add(
    <>
      <Code ref={code} fontSize={44} fontFamily={'JetBrainsMono NF, monospace'} offsetX={-1} x={-760} code={`function sum(a, b) {
  return a + b;
}`} />
      <Txt ref={caption} y={380} fontSize={40} fill={ACCENT} fontFamily={'Roboto, sans-serif'} text={'simple version'} />
    </>,
  );
  yield* waitFor(1);
  // CONTENT: each step swaps the code with an animated transition
  yield* all(
    code().code(`function sum(...nums) {
  return nums.reduce((t, n) => t + n, 0);
}`, 1.2),
    caption().text('takes any number of values', 0.6),
  );
  yield* waitFor(0.6);
  yield* code().selection(lines(1), 0.6);
  yield* caption().text('reduce adds up the total', 0.6);
  yield* waitFor(1.2);
  yield* all(code().code.append(`

sum(1, 2, 3); // 6`, 1), code().selection(lines(4), 0.6), caption().fill(INK, 0.6));
  yield* waitFor(1.5);
});
