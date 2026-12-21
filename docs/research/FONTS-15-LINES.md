# Old and new Madina fonts on 15-line pages

Date: 2026-12-21. Code: [spikes/layout/draw_pages.py](../../spikes/layout/draw_pages.py). Only the line breaks of page 443 were compared with a printed mushaf.

Both fonts are by DigitalKhatt (OFL 1.1). Line breaks follow [decision 0003](../decisions/0003-page-layout.md).

| | Old Madina | New Madina |
|---|---|---|
| Letters | Heavier strokes | Thinner strokes |
| Word gaps at natural width | Clearer | Very tight on full lines |
| Mark in 11:41 | Hollow diamond | Filled dot |
| Missing code points | U+06EA, U+06EB (same mapping works) | Same |

**Decision: offer both**, as bold and light ([0004](../decisions/0004-bold-and-light.md)). Bold is the default because it belongs to the same edition as our text and layout.

## Filling the lines

Every line fills the page width exactly, using the fonts' own letters. The text and the order of the letters stay the same (checked on every line).

- **Short lines:** word gaps widen first, then letters are lengthened by the font makers' published rules (MIT, ported in [justify.py](../../spikes/layout/justify.py)): which letters, in which order, and which pairs never.
- **Long lines:** the fonts' narrow letters are used. In bold, letters stay wider wherever narrowing would make marks touch, and the rest of the line narrows further. What is left is squeezed sideways.
- **Centred:** pages 1 and 2, and 7 surah endings shorter than 72% of the page. That limit is a guess. An earlier version also centred 219 (light) and 243 (bold) lines inside surahs; a printed page 443 showed that this was wrong.

| All 604 pages | Bold | Light |
|---|---|---|
| Lines with lengthened letters | 4,645 | 4,710 |
| Lines with narrow letters | 1,520 | 1,519 |
| Lines still squeezed by more than 5% | 15 (worst 9%, page 577 line 10) | 0 (worst 2%) |
| Marks that newly touch a neighbour | 0 | 9 (kasra and dots below, e.g. page 376 line 3) |
| Neighbouring lines that touch | 0 | 0 |

Page 604 line 14 has very few words, so its gaps are wide. Narrow letters need extra outlines in the light font; the size for the full Quran is not measured yet.

![Page 226](pages/fonts-page-226.png)
![Page 3](pages/fonts-page-3.png)

Also: [page 443](pages/fonts-page-443.png), [page 604](pages/fonts-page-604.png).

## Problems found

1. **Fixed: tanween with a small mim was unreadable (339 words), in both fonts.** Tanzil writes a full tanween plus the small mim (U+064C U+06E2, as in 2:10 and 112:4). The font makers write a single vowel plus the mim in the same 339 words, and the fonts only have room for that. Both weights are now drawn that way; the text is unchanged. The ustadz should confirm it.
2. **Tanzil does not mark staggered tanween (6,643 words).** The makers' text for this edition uses a separate form (U+08F0 to U+08F2) in these words; Tanzil uses the ordinary tanween everywhere. Nothing was changed. Whether to show it is a decision for the owner and the ustadz, and must come from a reviewed source, not from application code.

## On the phone

Same phone and method as in [RENDERING.md](RENDERING.md#flutter-on-an-android-phone), wrapped view, both weights. All 10 pages match their references: at most 9 pixels differ in bold and 39 in light, with no mark missing or moved. Dropped frames over 9 turns: bold 8 with pauses and 3 without, light 8 and 4, blank pages 3 and 0 (one run).

![Bold and light on the phone](phone-bold-light.png)

### 15-line pages

14 pages in both weights (1, 2, 3, 19, 50, 187, 226, 236, 293, 440, 443, 570, 577, 604) were drawn on the phone and compared with Chrome. No mark is missing or moved. Up to 179 pixels differ in bold and 874 in light (0.04%).

Dropped frames over 9 turns, one run: bold 12 with pauses and 2 without, light 3 and 9, blank pages 24 and 3.

Neighbouring lines are 2.2 font sizes apart. As a control for the check that no lines touch, the same check with lines 30% closer found 619 pairs in bold (before letters were lengthened).

On this phone (384 dp wide) a full page is slightly taller than the space left under the test buttons, so the last line needs a small scroll. The reader should hide its controls to show all 15 lines.

![Page 443 in bold and light](phone-15-lines.png)
