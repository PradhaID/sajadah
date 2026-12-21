// Compares pages drawn by Flutter on the phone with the SVGs from ../rendering/shape.py, drawn by Chrome.
// Usage (from a folder with playwright, pixelmatch, pngjs): node compare.mjs SVG_DIR PHONE_DIR [lines]
// `differ` ignores smoothed edge pixels; `inkOnly` counts pixels blank in one image and solid in
// the other with no ink within 2 px, which is what a missing or moved mark looks like.
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
const need = createRequire(resolve(process.cwd(), 'x.js'));
const { chromium } = need('playwright'), { PNG } = need('pngjs');
const pm = need('pixelmatch'), pixelmatch = pm.default ?? pm;
const [svgs, phone] = process.argv.slice(2);
const LINES = process.argv[4] === 'lines'; // the 15-line pages instead of the wrapped ones
const PAGES = LINES ? [1, 2, 3, 19, 50, 187, 226, 236, 293, 440, 443, 570, 577, 604] : [1, 2, 19, 50, 187, 226, 236, 293, 440, 604];
const KIND = LINES ? 'line' : 'glyph';
const dark = (p, i) => Math.min(p.data[i], p.data[i + 1], p.data[i + 2]);
function lonely(a, b) {
  let n = 0;
  for (let y = 2; y < a.height - 2; y++) for (let x = 2; x < a.width - 2; x++) {
    if (dark(a, (y * a.width + x) * 4) > 140) continue;
    let near = false;
    for (let dy = -2; dy <= 2 && !near; dy++) for (let dx = -2; dx <= 2; dx++)
      if (dark(b, ((y + dy) * a.width + x + dx) * 4) < 250) { near = true; break; }
    n += !near;
  }
  return n;
}
const browser = await chromium.launch({ channel: 'chrome' });
const rows = (await Promise.all(['oldmadina', 'madina'].map(async font => {
  const tab = await browser.newPage({ viewport: { width: 1520, height: 900 } }), out = [];
  for (const page of PAGES) {
    await tab.setContent(`<style>*{margin:0}svg{display:block}</style>${readFileSync(`${svgs}/${KIND}-${font}-${page}.svg`, 'utf8').replace(/<text.*?<\/text>/g, '')}`);
    const a = PNG.sync.read(await tab.locator('svg').screenshot({ path: `${phone}/ref-${KIND}-${font}-${page}.png` }));
    let b; try { b = PNG.sync.read(readFileSync(`${phone}/${KIND}-${font}-${page}.png`)); } catch { out.push({ font, page, error: 'no phone image' }); continue; }
    if (a.width !== b.width || a.height !== b.height) { out.push({ font, page, error: `size ${a.width}x${a.height} / ${b.width}x${b.height}` }); continue; }
    const diff = new PNG({ width: a.width, height: a.height });
    const differ = pixelmatch(a.data, b.data, diff.data, a.width, a.height, { threshold: 0.1 });
    writeFileSync(`${phone}/diff-${KIND}-${font}-${page}.png`, PNG.sync.write(diff));
    out.push({ font, page, differ, percent: +(100 * differ / a.width / a.height).toFixed(4), inkOnly: lonely(a, b) + lonely(b, a) });
  }
  return out;
}))).flat();
await browser.close();
console.table(rows);
if (rows.some(r => r.error || r.inkOnly)) process.exitCode = 1;
