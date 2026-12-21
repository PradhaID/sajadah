# Rendering tests: browsers and Flutter

Date: 2026-12-21. Code: [browsers](../../spikes/rendering/README.md), [Flutter](../../spikes/flutter_glyphs/README.md).

## Question

Can we colour tajweed without losing, moving or miscolouring letters?

## Method

Pages 1, 2, 19, 50, 187, 226, 236, 293, 440 and 604 (91 ayat), in two open-licensed fonts, on Chrome 159, Firefox 162 and Playwright's WebKit 27.2.

Every page was drawn with all tajweed colours set to black and compared with the uncoloured page. Any difference means colouring disturbed the letters. This check cannot see wrong colours, so page 236 and parts of others were also checked by eye.

## Results

| Method | Chrome | Firefox | WebKit |
|---|---|---|---|
| Highlight API | **Letters disappear**, both fonts | Identical shapes | Identical shapes, but **colours a whole word** in 12:5 |
| Coloured spans, one box per word | Edge pixels only, but some small alifs stay uncoloured | Identical shapes | **Marks change or move** |
| Pre-shaped glyphs | Complete, correctly coloured | Not run | Not run |

Examples: in Chrome the Highlight API removed the jim from a word in 12:6 and the sad from one in 1:6 (DigitalKhatt).

No live-text method was correct in every browser.

![Page 236. From top: Chrome spans, WebKit Highlight API and pre-shaped glyphs in DigitalKhatt; Chrome spans and pre-shaped glyphs in Amiri](rendering-page-236.png)

## Fonts

| | DigitalKhatt Madina | Amiri Quran |
|---|---|---|
| Coverage | Complete after [mapping two marks](#the-two-missing-marks) | Complete |
| Appearance | Close to the Madinah mushaf | Bulaq style |
| Waqf marks | Above the word, after [a fix](#waqf-and-saktah-signs) | Float far above the line with our text |
| Full Quran, pre-shaped (gzip) | 723 KB positions + 56 KB outlines | 493 KB + 80 KB |

## Pre-shaped glyphs

HarfBuzz runs once in the content build. It stores which glyph goes where and which letter it represents. Web and mobile draw the outlines and set each glyph's colour.

- Same result on every device, sharp at any size, and words can still wrap.
- 21,230 distinct words use 342 glyphs in DigitalKhatt. Shaping took 3 seconds.
- 87 of 11,364 test glyphs cover letters with different colours. **Solved for both Madina fonts:** see [Colours and shapes](#colours-and-shapes).
- Web pages need a real text layer for screen readers, copying and search.

## The two missing marks

Tanzil marks the imala in 11:41 with U+06EA and the ishmam in 12:11 with U+06EB. DigitalKhatt Madina has neither code point, but it can draw both marks:

| Ayah | Tanzil | [Font makers' own Madinah text](https://github.com/DigitalKhatt/digitalkhatt-js/tree/17ea160e96c4d7cc35a126963868209ee09516e1) | Drawn as |
|---|---|---|---|
| 11:41 | U+06EA | U+065C, same word and position | Filled dot below |
| 12:11 | U+06EB | U+06EC, same word and position | Filled dot above |

The [tracing images](https://github.com/DigitalKhatt/madinafont/tree/7f72a130/images) for the font (`filleddotlow.jpg`, `filleddot.jpg`) show filled dots in exactly these two words. The makers' older font traced a hollow diamond in 11:41 (`lozengebelow.jpg`), so the sign differs between mushaf editions.

`shape.py` therefore draws Tanzil's code points with the font's existing dots. **The Quran text is unchanged** and no outline was drawn by us. Of 78,100 words, only these two changed, and their glyphs are identical to those from the makers' encoding. No glyph is now missing in the full Quran.

For the ustadz: confirm filled dots are right for both, and that the dot in 11:41 is not too close to the ra above it (the gap is 2% of the font size).

![The two words after the fix](marks-11-41-12-11.png)

## Waqf and saktah signs

Tanzil writes a space before each of these signs. DigitalKhatt only lifts a sign above the word when it directly follows the letter, so 3,646 of 4,359 waqf signs were drawn on top of letters.

`shape.py` now handles this while shaping. **The Quran text is unchanged.**

1. The space before the sign is skipped, as in the font makers' own text. That left 113 signs touching something.
2. A sign that is still closer than 2% of the font size to other ink is raised until it is clear ([waqf.py](../../spikes/rendering/waqf.py)). 176 signs moved, typically by 8% of the font size; the most is 55%, in 2:125.
3. In 69:28, 75:27 and 83:14 an invisible joiner (U+034F) keeps the sukun on its letter. Without it the sukun moved onto the saktah sign. The makers' text does the same.

Checked over the full Quran: all 4,366 signs are clear, and the build stops if one touches. In all 4,363 affected words every letter and other mark keeps its shape and position. Amiri still draws these signs from the text as written.

All 10 pages in both fonts were compared again on the phone after this fix, with no mark missing or moved.

For the line layout: the highest sign reaches 1.74 and the lowest ink 0.80 times the font size, and lines are 2.2 apart, so ink from two lines could meet in rare cases. The 15-line layout was [checked on all 604 pages](FONTS-15-LINES.md#15-line-pages): none do. The wrapped view is not checked.

![Page 187 after the fix, drawn by Chrome](waqf-page-187.png)

## Flutter on an Android phone

Samsung SM-A566B, Android 17, 120 Hz screen, Flutter 3.50.1 (Impeller, Vulkan). Same 10 pages, both fonts, pre-shaped glyphs.

**Correctness: pass.** Each page was drawn on the phone at 1520 px wide and compared with the reference SVG drawn by Chrome. At most 49 pixels differed per page (0.0016%), and no mark was missing or moved. Madina pages 226 and 236 were tested without 11:41 and 12:11; the marks were fixed later and those two ayat were included in the later run below. This compares two drawings of the same glyph data; it does not check the shaping or the tajweed.

**Page turns: outlines are too slow to draw every frame.** Profile build, automatic 300 ms turns, two passes. One frame at 120 Hz is 8.3 ms.

| Raster time per frame | Median | 95% under | Worst |
|---|---|---|---|
| DigitalKhatt, outlines drawn every frame | 19.3-19.5 ms | 23.3 ms | 25.2 ms |
| Amiri, outlines drawn every frame | 15.3-15.4 ms | 17.4 ms | 23.2 ms |
| DigitalKhatt, page drawn once to an image | 1.3-1.4 ms | 3.6-5.7 ms | 39.7 ms |
| Amiri, page drawn once to an image | 1.4-1.6 ms | 5.3-6.9 ms | 83.8 ms |

Single slow frames remained with whole-page images, because a new page was drawn in one go during the turn.

**Fixed by preparing pages in strips.** Each page is drawn ahead of time as 120 dp strips, at most one per frame: the current page first, then two pages on each side. During a turn only the immediate neighbours are prepared. A strip that is not ready is drawn from the outlines, so a page is never shown incomplete.

Dropped frames during 9 automatic turns of 300 ms (about 340 frames at 120 Hz):

| | 300 ms pause between turns | No pause | Longest wait |
|---|---|---|---|
| Whole-page images (before), one run | 79-98 | 59-60 | 109 ms |
| Strips (now), two runs | 6-9 | 4-6 | 44 ms |
| Blank pages (control), one run | 23 | 3 | 35 ms |

The remaining drops are about what blank pages cost on this phone, and most fall in the first 100 ms of a turn. The cause of those was not investigated. Results vary between runs. The test app used 384 MB in total, 252 MB of it graphics, with five pages kept; check this on a low-memory phone.

All 10 pages in both fonts were compared again on the phone using the joined strips, now including 11:41 and 12:11: at most 49 pixels differ and no mark is missing or moved.

![Page 604 in Amiri on the phone](flutter-page-604.png)

## Not tested

iPhone, a low-end Android phone, dark mode, smoothness when turning by hand, and all 604 pages. Tajweed correctness was not judged.

## Colours and shapes

Date: 2026-12-21. Both Madina weights.

- **Colours never change a shape.** Letters are placed before colours are added. In Chrome, the 28 sample 15-line pages have ink in exactly the same places in colour and in plain black. On the Android phone the same holds for all 48 test pages, wrapped and 15-line (`--dart-define=PLAIN=true` draws everything black). As a control, a page shifted by 2 pixels was detected.
- **No two rules compete for one shape.** In the whole Quran, 6,119 glyphs per weight were shaped together with characters of another colour. Each time it is one rule and plain text, never two rules.
- **Rule for these glyphs:** a mark takes the colour of its own character, and everything else that of the letter. The tajweed data decides, not the code. 5,924 are small alefs on a tatweel, already correct. The other 195 are in 85 words with a tanween, vowel or small mim on a hamza, such as 11:38; before, the hamza and its letter were coloured too, though the data marks only the mark.
- All 60,023 matched tajweed marks have a visible colour. The 34 unmatched marks are a Phase 1 task.

Check: [check_colours.py](../../spikes/layout/check_colours.py). Whether the marks themselves are correct is for the ustadz.

### Brighter colours

The first colours were too close to black (the owner noticed on 2026-12-21). New colours, now in `content/colours.json`:

| Rule | Before | Now | Distance from black, before and now | Contrast on white |
|---|---|---|---|---|
| Silent, hamzat wasl, lam shamsiyyah | `#6b6b6b` | `#8c8c8c` | 35, 46 | 3.4 |
| Ghunnah, idgham shafawi | `#b3261e` | `#e6002e` | 37, 47 | 4.8 |
| Ikhfa | `#00703c` | `#00a03c` | 32, 47 | 3.4 |
| Madd | `#8e24aa` | `#b01eff` | 38, 51 | 4.7 |
| Idgham | `#a34700` | `#e06a00` | 36, 51 | 3.4 |
| Iqlab | `#7a4a00` | `#0093b0` | 29, 45 | 3.6 |
| Qalqalah | `#0b57d0` | `#0a5cff` | 37, 45 | 5.3 |

Distance is in OKLab, times 100. Contrast stays above 3:1, the usual minimum for large text. Letter shapes are identical on 28 pages in Chrome. [Before and after](colours-before-after.png).

Colour-blind readers still cannot tell some pairs apart (madd and qalqalah; ghunnah and ikhfa), so the reader must also name the rule when a word is tapped. Dark mode needs its own colours.

## Real Safari

Date: 2026-12-21. Safari 27.2 on a Mac, both Madina weights, 48 test pages (14 with 15 lines and 10 wrapped, per weight). Method: [safari.py](../../spikes/rendering/safari.py) draws the SVG pages in the real browser at normal (1x) resolution and saves them.

- Against Chrome, no mark is missing or moved. At most 5,440 pixels differ (0.25%, light, page 577), from edge smoothing.
- In colour and in plain black, ink is in exactly the same places.

Not tested: Safari on an iPhone, pages on screen at Retina resolution, page turns (the website does not exist yet), and older Safari versions.
