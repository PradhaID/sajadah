# 0003: Older Madinah edition for the 15-line layout

Date: 2026-12-21. Status: accepted by the project owner. Page 443 matches a printed page; more pages must still be compared, ideally in the older Madinah print.

## Context

DigitalKhatt publishes line-by-line layouts of two Madinah editions under the MIT licence: an older one and the newer 1441H one. Both match our text word for word (77,433 words, no exceptions), but they are not interchangeable:

| | Older edition | Newer edition (1441H) |
|---|---|---|
| Page starts equal to Tanzil | 604 of 604 | 579 of 604 |
| Waqf and saktah signs equal to Tanzil | 4,363 of 4,364 | 4,063 of 4,415 |
| Line numbers equal to Quran.com (77,383 comparable words) | All but 1 | About 91% |

## Decision

Use the older edition's line breaks. They belong to the same edition as our Tanzil text and page numbers. Store positions only ([spikes/layout](../../spikes/layout/README.md)).

## Consequences

- Page numbers stay the same as on the old site.
- 7,975 of 83,669 word and ayah-number positions differ from the newer print; readers holding that print will see some lines, pages and waqf signs differ.
- DigitalKhatt Madina is drawn after the newer print. Lines must be stretched or tightened to fit, and the dot in 11:41 is a hollow diamond in the older print. DigitalKhatt's old Madina font (OFL 1.1) should be compared before the font is final.
- On small phones, text may still wrap freely; the printed layout is a separate view.

## To check in a printed mushaf

- 36:52: Quran.com puts the 11th word on line 12 of page 443, our source on line 13. **Settled: line 13.** A photo of page 443 from an Indonesian 15-line mushaf, sent by the owner, has all 15 lines starting on the same words as ours. That print uses Indonesian spelling and waqf signs, so it confirms line breaks only. The photo is not stored here.
- 19:38: Tanzil has a waqf sign (U+06D6) that the source does not. Nothing was changed.

Quran.com was used only for comparison. For 306 words on 26 pages its API reports a different page or line; apart from the word in 36:52, only the page number differs.
