// render.mjs — render the Motion Canvas project without a window (3.x only renders from its editor).
// Starts Vite on 127.0.0.1, opens the editor in headless Chrome, clicks "Render" and waits for the MP4 in output/.
//   node render.mjs [--size 1080x1920] [--timeout 300]
import {spawn} from 'node:child_process';
import {existsSync, readdirSync, statSync, readFileSync, writeFileSync} from 'node:fs';
import puppeteer from 'puppeteer-core';

const args = process.argv.slice(2);
const opt = (k, d) => { const i = args.indexOf(k); return i >= 0 ? args[i + 1] : d; };
const timeout = Number(opt('--timeout', 300)) * 1000;
const size = opt('--size', null);
const PORT = 9123;
const chrome = ['/usr/bin/google-chrome-stable', '/usr/bin/chromium'].find(existsSync);

const metaPath = 'src/project.meta';
const original = readFileSync(metaPath, 'utf8');
if (size) {
  const [x, y] = size.split('x').map(Number);
  const m = JSON.parse(original); m.shared.size = {x, y};
  writeFileSync(metaPath, JSON.stringify(m, null, 2));
}
const started = Date.now();
const vite = spawn('npx', ['vite', '--port', String(PORT), '--strictPort', '--host', '127.0.0.1'], {stdio: 'ignore', detached: true});
const cleanup = () => { try { process.kill(-vite.pid); } catch {} if (size) writeFileSync(metaPath, original); };
process.on('exit', cleanup);

try {
  await new Promise(r => setTimeout(r, 4000));
  const browser = await puppeteer.launch({executablePath: chrome, headless: true, args: ['--no-sandbox', '--window-size=1600,1000']});
  const page = await browser.newPage();
  await page.setViewport({width: 1600, height: 1000});
  await page.goto(`http://127.0.0.1:${PORT}/`, {waitUntil: 'networkidle0', timeout: 60000});
  const hasButton = async (re) => page.evaluate((src) => {
    const r = new RegExp(src, 'i');
    return [...document.querySelectorAll('button')].some(b => r.test(b.textContent.trim()));
  }, re.source);
  const clickByText = async (re) => page.evaluate((src) => {
    const r = new RegExp(src, 'i');
    const el = [...document.querySelectorAll('button')].find(b => r.test(b.textContent.trim()));
    if (el) { el.click(); return true; } return false;
  }, re.source);
  if (!(await clickByText(/^render$/))) {
    // the button is in the video settings tab
    await page.evaluate(() => { const t = [...document.querySelectorAll('[title]')].find(e => /video settings|rendering/i.test(e.title)); t && t.click(); });
    await new Promise(r => setTimeout(r, 800));
    if (!(await clickByText(/^render$/))) throw new Error('Render button not found');
  }
  const t0 = Date.now();
  let out = null;
  while (Date.now() - t0 < timeout) {
    await new Promise(r => setTimeout(r, 1500));
    const fresh = existsSync('output') ? readdirSync('output').filter(f => f.endsWith('.mp4') && statSync(`output/${f}`).mtimeMs > started) : [];
    if (fresh.length) {
      const f = `output/${fresh[0]}`; const s1 = statSync(f).size;
      await new Promise(r => setTimeout(r, 2500));
      if (statSync(f).size === s1 && s1 > 0 && !(await hasButton(/^abort$/))) { out = f; break; }
    }
  }
  await browser.close();
  if (!out) throw new Error('timed out with no MP4 in output/');
  console.log(out);
} catch (e) { console.error('✘', e.message); process.exitCode = 1; } finally { cleanup(); }
