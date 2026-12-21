# Flutter glyph test

Throwaway Phase 0 app. Draws the pre-shaped pages from `../rendering/shape.py` with no Quran text and no font. Results: [RENDERING.md](../../docs/research/RENDERING.md#flutter-on-an-android-phone). Tajweed marks are **not reviewed**.

Swipe to turn pages. The buttons switch between 15 lines and wrapped text, and between bold and light. An ayah whose font lacks a mark is left out and named on screen.

| Build flag | Effect |
|---|---|
| `--dart-define=EXPORT=true` (debug build) | Writes every page as PNG to the app's `code_cache` |
| `--dart-define=MEASURE=true` (profile build) | Turns pages by itself and logs frame times and dropped frames as `GLYPHTEST` |

Pull the PNGs with `adb exec-out run-as id.pradha.glyph_test cat code_cache/glyph-madina-1.png`, then run `compare.mjs SVG_DIR PNG_DIR` (add `lines` for the 15-line pages) from a folder with `playwright`, `pixelmatch` and `pngjs`.

`assets/*.json` hold glyph outlines from DigitalKhatt's Old Madina (bold) and New Madina (light), both OFL 1.1. Sources, checksums and licences: [../rendering/README.md](../rendering/README.md).
