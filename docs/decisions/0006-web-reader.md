# 0006: Web reader

**Status:** built, not deployed

## Context

The reader must work without a database, start turning a loaded page within one frame, finish within 200 ms, and send under 50 KB of compressed HTML per page.

## Decision

- `cmd/server` checks the packs in `build/content` against their manifest and keeps them in memory. It draws a page as SVG when asked.
- Each letter shape is written once per page and reused. Outlines are rounded to 3 font units (each rounding moves a point by at most 0.06 pixels on a page 704 pixels wide; a few can add up to about a quarter of a pixel between neighbouring letters; no gap was seen at 3× zoom). Drawing data in the packs is not rounded.
- The SVG is hidden from screen readers. They get the exact source text, one paragraph per ayah.
- Pages work without JavaScript. The script adds swiping, notes, word rules, text size and last read.
- Settings are cookies, so the first drawing is already right. Notes and last read stay in the browser under the old keys and formats.
- Never set `inert` on a whole page: it restyles thousands of letters and holds up the last frame of a turn. Only the text and links of closed pages are inert. Pages load ahead of a swipe while it moves (four in the reading direction); waiting until it stopped showed blank pages on a phone.
- `/{surah}:{ayah}` opens the printed page that contains the ayah. There are no separate page addresses.
- Search compares simplified copies of the translations and of the Arabic text, made at start and kept in memory. The shown text is always the original. Arabic results show the drawn line.
- Dark mode has its own rule colours in `content/colours.json`.
- npm is used only to build: Tailwind CSS and TypeScript. Nothing from npm is sent to readers except the generated CSS.

## Consequences

- All Bold pages are under 50 KB. **100 of 604 Light pages are over it** (largest about 70 KB with one translation): Light has up to 550 different shapes on a page.
- `internal/web/static/app.css` and `reader.js` are generated. Run `npm run build` after changing `internal/web/src` or the templates, then rebuild the server.
- The server trusts its own content folder. It does not check the manifest signature; the app must.
