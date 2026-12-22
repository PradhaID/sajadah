# 0010: Our own Iqra 1 reading drills

## Context
Iqra 1 teaches the 29 hijaiyah letters with fathah, then two and three letters joined. The published Iqra books are copyrighted, and scans online carry no licence, so nothing is taken from them. Only the teaching method is followed.

## Decision
- `content/hijaiyah.json` lists the letters with their names and fathah readings in Indonesian and English. It is the project's own table.
- `content/tools/iqra1.py` writes the drills into `content/lessons.json` with a fixed random seed, so a run gives the same drills every time. Alif and hamzah only appear alone.
- `cmd/build-content` checks each drill and fills in the Arabic (letter + U+064E fathah) and its reading (`quran.FillDrills`). Drills are letters, never Quran text.
- The website sets drill letters in the Madina font (DigitalKhatt, SIL OFL 1.1, the same file as `content/sources/fonts/madina.woff2`), served as a hashed static asset. The security policy now allows `font-src 'self'`. Quran text is still drawn only from pre-shaped glyphs.
- No item may spell a word of the Quran, compared by letters against the built core pack. Doubled letters that are Quran words are left out, so the same-letter lesson has 21 items, not 24.
- In "apart, then joined", the first letter is never dal, dzal, ra, zai or wau, which do not join the next letter.
- The tool shapes every item with the font and fails on a missing glyph. Run it with the venv python (uharfbuzz).

## Consequences
- The drill sequence and the readings (for example ح and ه both read "ha" in Indonesian) are not reviewed by an ustadz yet.
- Changing the drills means editing the tool and running it again, then building the content.
- The app does not show drills yet.
- The Madina font draws a final ya without dots (as in the Madinah mushaf), which children may not expect.
