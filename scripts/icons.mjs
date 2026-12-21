// Draws the PNG icons from internal/web/static/icon.svg with Chrome (Playwright). Run: node scripts/icons.mjs OUTDIR
// then scripts/icons.py turns them into the files in internal/web/static.
import { chromium } from 'playwright'; import fs from 'fs';
const svg = fs.readFileSync(new URL('../internal/web/static/icon.svg', import.meta.url), 'utf8'), out = process.argv[2];
const b = await chromium.launch({ channel: 'chrome' });
for (const [n, pad, bg] of [[256, 0, 'transparent'], [96, 0, 'transparent'], [180, 0, '#fff'], [192, 0.1, '#0b6b4f'], [512, 0.1, '#0b6b4f']]) {
  const t = await b.newPage({ viewport: { width: n, height: n } }), m = Math.round(n * pad);
  await t.setContent(`<style>*{margin:0}body{background:${bg}}</style><img style="margin:${m}px" src="data:image/svg+xml;base64,${Buffer.from(svg).toString('base64')}" width=${n - 2 * m} height=${n - 2 * m}>`);
  await t.screenshot({ path: `${out}/icon-${n}.png`, omitBackground: bg === 'transparent' });
}
await b.close();
