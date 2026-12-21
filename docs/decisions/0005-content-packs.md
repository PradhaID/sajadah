# 0005: Content packs are compressed JSON

Date: 2026-12-21. Status: accepted by the project owner. It replaces the downloaded SQLite file planned in the research.

## Context

Go's standard library cannot write SQLite, so a SQLite pack would add a dependency, and SQLite files are harder to rebuild byte for byte. The whole core pack is 452 KB compressed. It fits in memory on any phone.

## Decision

- `cmd/build-content` writes `core-<content hash>.json.gz` and `manifest.json`, using only the standard library.
- The website and the app read the same file. The app can keep user data, and a search index if needed, in its own SQLite file.
- The pack names the exact text (version and SHA-256) that its tajweed and line positions belong to.
- `pages-bold` and `pages-light` hold the 604 printed pages as placed glyphs, without any text. A reader needs only the chosen weight.
- A page pack holds one JSON value per line: a head, 604 pages, then one line per glyph shape, in the order of the head's `glyphs` list. A phone reads only the lines the open page needs.
- Each glyph stores its tajweed rule, not a colour. Colours come from `content/colours.json`.
- Glyphs are grouped by word in reading order, so a tapped word can be found in the core pack.
- Drawings name the core content they were made from. The build refuses drawings of other content.
- Ayat are stored exactly as in the source. The basmala stays inside ayah 1; the pack gives its length.
- All positions count Unicode code points.
- The manifest will be signed with Ed25519. Signing and checking are tested with a throwaway key. **No real key exists.** The owner must create and keep it outside this project.

## Consequences

- The same input gives the same bytes with the same Go version, which `go.mod` pins. Another version may compress differently. Tested on one Mac only.
- Unpack and read packs on a background thread. Flutter only lets the main thread turn outlines into shapes (about 5 ms a page).
- Loading is fast enough to need no SQLite copy (below). A real low-end phone is still untested.

## Loading time

Time from opening the file until one page's shapes are ready, on a Samsung SM-A566B in profile mode. Median of 7 runs. "Slow cores" limits the work to the phone's four slower cores (1.95 GHz), to imitate a cheaper phone.

| Pack | All cores | Slow cores |
|---|---|---|
| Core | 30 ms | 110 ms |
| Bold pages | 61 ms | 166 ms |
| Light pages | 77 ms | 230 ms |
| Bold, as one JSON value (first try) | 193 ms | 672 ms |
| Light, as one JSON value (first try) | 237 ms | 862 ms |

Not included: starting the app, checking the SHA-256, and painting. Unpacking is now the largest part, up to 122 ms. Test code: `spikes/flutter_glyphs/tool_load_test.dart.txt`.
