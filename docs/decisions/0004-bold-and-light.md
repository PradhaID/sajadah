# 0004: Bold and light Quran text

Date: 2026-12-21. Status: accepted by the project owner. The default (bold) is a recommendation.

## Decision

Readers choose the weight of the Quran text, on web and mobile:

| Setting | Font (both OFL 1.1) |
|---|---|
| Bold (default) | DigitalKhatt Old Madina |
| Light | DigitalKhatt New Madina |

## Consequences

- Text, tajweed data, pages and the 15 printed lines are the same in both. In the wrapped view, lines can break differently because letter widths differ.
- A few shapes follow each font's own print, such as the mark in 11:41 (hollow diamond in bold, filled dot in light) and the ayah number frames.
- The second weight adds about 0.8 MB compressed to the first sync. Include both, so switching works offline.
- Every rendering check and the ustadz's review must cover both weights.
- Remember the choice as user data; content updates must not reset it.
