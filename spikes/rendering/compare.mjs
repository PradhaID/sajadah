// Draws every page with all tajweed colours set to black. If colouring does not
// disturb shaping, the image must equal the uncoloured page.
// Usage (needs playwright, pixelmatch, pngjs): node compare.mjs OUT_DIR [chrome firefox webkit]
// LAYOUT=flow tests continuous text instead of word boxes.
import { createRequire } from 'node:module';
import { mkdirSync, writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { resolve } from 'node:path';
const need = createRequire(resolve(process.cwd(), 'x.js'));
const pw = need('playwright'), { PNG } = need('pngjs');
const pm = need('pixelmatch'), pixelmatch = pm.default ?? pm;
const [out, ...names] = process.argv.slice(2);
mkdirSync(out, { recursive: true });
const layout = process.env.LAYOUT ?? 'word';
const base = pathToFileURL(resolve(import.meta.dirname, 'index.html')).href;
const PAGES = [1, 2, 19, 50, 187, 226, 236, 293, 440, 604];

async function run(engine) {
  const browser = await (engine === 'chrome' ? pw.chromium.launch({ channel: 'chrome' }) : pw[engine].launch()), rows = [];
  await Promise.all(['madina', 'amiri'].map(async font => {
    const tab = await browser.newPage({ viewport: { width: 820, height: 900 }, deviceScaleFactor: 2 });
    const shot = async (page, method, black = true) => {
      await tab.goto(`${base}?shot&page=${page}&font=${font}&method=${method}&layout=${layout}${black ? '&black' : ''}`);
      await tab.waitForSelector('body[data-ready=yes]', { state: 'attached' });
      const loaded = await tab.evaluate(f => [...document.fonts].some(x => x.family.replaceAll('"', '') === f && x.status === 'loaded'), font);
      if (!loaded) throw new Error(`${engine}: ${font} not loaded`);
      return tab.locator('main').screenshot(black ? {} : { path: `${out}/${engine}-${font}-${page}-${method}.png` });
    };
    for (const page of PAGES) {
      const plain = PNG.sync.read(await shot(page, 'plain'));
      const row = { engine, font, page };
      for (const method of ['plain', 'highlight', 'span']) {
        const img = PNG.sync.read(await shot(page, method));
        if (img.height !== plain.height || img.width !== plain.width) { row[method] = `size ${plain.height}->${img.height}`; continue; }
        const diff = new PNG({ width: img.width, height: img.height });
        row[method] = pixelmatch(plain.data, img.data, diff.data, img.width, img.height, { threshold: 0.1 });
        if (row[method] && method !== 'plain') writeFileSync(`${out}/diff-${engine}-${font}-${page}-${method}.png`, PNG.sync.write(diff));
      }
      if ([1, 226, 236, 293].includes(page)) { await shot(page, 'highlight', false); await shot(page, 'span', false); }
      rows.push(row);
    }
  }));
  const api = await (await browser.newPage()).evaluate(() => !!CSS.highlights);
  console.log(engine, browser.version(), 'Highlight API:', api);
  await browser.close();
  return rows.sort((a, b) => a.font.localeCompare(b.font) || a.page - b.page);
}
const done = await Promise.allSettled((names.length ? names : ['chrome', 'firefox', 'webkit']).map(run));
for (const d of done) d.status === 'fulfilled' ? console.table(d.value) : (console.error(d.reason.message), process.exitCode = 1);
