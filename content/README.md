# Content

| Path | What it is |
|---|---|
| `sources.json` | Every pinned file with version, checksum, address and licence |
| `sources/` | Untouched originals. Never edit them |
| `layout/lines.json` | Where each printed line starts, made by `tools/build_layout.py` |
| `tajweed/` | For reviewed corrections. Empty until an ustadz has checked the marks |
| `lessons.json` | Lesson titles, addresses and the tajweed rules each lesson is about. No Quran text |
| `colours.json` | Colour of each tajweed rule, for light and dark backgrounds. Changing it needs no new drawings |
| `tools/` | Python tools: layout, page drawings and review pages. `mushaf.py` holds the shaping |

The Python tools need the packages in `tools/requirements.txt`.

Build and check everything. If the text, tajweed, layout or sources changed, this stops and asks for new drawings:

```bash
go run ./cmd/build-content
```

Draw all 604 pages in both weights (about 30 seconds), then run the build again:

```bash
python3 content/tools/draw_pages.py
```

Make the review pages in `build/review/`:

```bash
python3 content/tools/review_report.py
```

## Translations

All come from QuranEnc.com. The first of each language in `sources.json` is its standard one, shown until a reader chooses another. Its [terms](https://quranenc.com/en/home) apply wherever they are shown: no changes, name the publisher and QuranEnc.com, show the version, report mistakes to them, use the latest version. Keep the footnotes reachable.

To update one: compare the version in `sources.json` with `https://quranenc.com/api/v1/translations/list/`. If it is newer, add the new CSV, remove the old one, and update path, version and checksum in `sources.json`. Check this before every release.

## How tajweed marks are moved

The marks count characters in Tanzil 1.0.2; readers see 1.1. `internal/quran/remap.go` accepts only a fixed list of spelling differences and stops on any other. Nothing is matched by similarity.

| Difference in 1.1 | Effect |
|---|---|
| Waqf, sajdah and section signs, with their space | Skipped. If one falls inside a mark, the mark is listed for the reviewer (740) |
| Added tatweel | Skipped |
| U+0621 becomes U+0640 U+0654 | Mark moves to the U+0654 |
| U+06E6 becomes U+0640 U+06E7 | Mark moves to the U+06E7. Listed for the reviewer (34) |
| U+0649 becomes U+0640 | Mark moves to the U+0640 |
| One extra space in 2:181, 8:6 and 13:37 | Skipped, in those three ayat only |

Four places (listed in the report) have the same U+06E7 spelling but no mark in the source. Nothing was added there.

### Left out: Indonesian Translation - Sabiq Company 1.1.3

Checked on 22 December 2026 and not added: at 17:33 the text marks a footnote as `[474` without its closing bracket, so the note cannot be matched to its mark. The terms forbid changing the text. Report it to QuranEnc and add the translation once a corrected version is published.
