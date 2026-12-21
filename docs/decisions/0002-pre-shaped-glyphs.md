# 0002: Pre-shaped glyphs for Quran text

Date: 2026-12-21. Status: **proposed**, pending the open items below.

## Context

The [browser test](../research/RENDERING.md) found no way of colouring live text that was correct in Chrome, Firefox and WebKit. One method made letters disappear.

## Proposal

Shape Quran text with HarfBuzz in the content build. Web and mobile draw the same stored glyphs. Fonts: [0004](0004-bold-and-light.md). The two missing marks are drawn with [the font's own filled dots](../research/RENDERING.md#the-two-missing-marks).

## Consequences

- Mobile prepares each page ahead of time as strips of image, at most one strip per frame. Drawing outlines every frame is too slow for 120 Hz.
- One rendering result to review instead of one per platform.
- The web needs an accessible text layer over the drawing.
- Glyph data must be rebuilt whenever the font or text changes.
- The build must fail on any missing glyph, and if a font update adds the two marks itself.

## To accept

1. Flutter draws the test pages correctly and smoothly on a real Android phone. **Done** on one mid-range phone, about as smooth as blank pages. [Results](../research/RENDERING.md#flutter-on-an-android-phone).
2. The two missing marks are solved. **Done**; an ustadz must confirm the filled dots.
3. A rule exists for glyphs that cover more than one colour. **Done**: [the tajweed data decides](../research/RENDERING.md#colours-and-shapes).
4. Waqf signs no longer overlap letters. **Done**: [all 4,366 signs checked](../research/RENDERING.md#waqf-and-saktah-signs).
5. Tanween with a small mim is readable. **Done** ([339 words](../research/FONTS-15-LINES.md#problems-found)).
6. An ustadz accepts the appearance.
