# 15-line page layout

`lines.json` lists where each printed line starts in our Tanzil text: 604 pages, 9,046 lines, positions only. Format and checks are in `build_layout.py`.

```bash
python3 build_layout.py uth.txt quran_text_old_madinah.ts
```

| File | Source | Licence | SHA-256 |
|---|---|---|---|
| `quran_text_old_madinah.ts` | DigitalKhatt/digitalkhatt-js at `17ea160`, `apps/site-angular/src/app/services/` | MIT | `08972d48c6c250fda4ce9c58a2f23be52c17b0cf097ac093a040e3c392b79f07` |
| `uth.txt` | Tanzil Uthmani 1.1 | CC BY 3.0, no changes | `7f30c647331a61100ebf24a80507dc0fcdd9f2df97f1312b5b2dfcb982a7f326` |
| `lines.json` | Generated | Keep the MIT notice below | `91821e4c42b7d7da5117ef4fd9c73e2a1e3dfdfd28ed748c3e9bfee2edcc18b4` |

`draw_pages.py` draws sample pages and the app's 15-line data. `justify.py` chooses which letters to lengthen; it is a Python port of DigitalKhatt's `just.service.ts` (same repository and commit, MIT).

Checks on all 604 pages: `check_lines.py` (lines that touch), `check_fill.py` (same letters, exact width), `check_marks.py` (marks that newly touch).

Only line positions and stretching rules are taken from DigitalKhatt; its Quran text is not used or stored here. Copyright (c) 2020-present DigitalKhatt contributors, MIT License.
