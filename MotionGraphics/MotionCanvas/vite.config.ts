import {defineConfig} from 'vite';
import motionCanvasPlugin from '@motion-canvas/vite-plugin';
import ffmpegPlugin from '@motion-canvas/ffmpeg';

// The 3.17 plugins are CJS: with "type": "module" the default export comes wrapped.
const unwrap = (m: any) => (typeof m === 'function' ? m : m.default);
const motionCanvas = unwrap(motionCanvasPlugin);
const ffmpeg = unwrap(ffmpegPlugin);

// 127.0.0.1 only: the editor is not exposed to the network.
export default defineConfig({
  server: {host: '127.0.0.1', port: 9000},
  plugins: [motionCanvas(), ffmpeg()],
});
