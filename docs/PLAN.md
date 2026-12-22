# Sajadah: project plan

Evidence and sources: [RESEARCH.md](RESEARCH.md). Rules for contributors and agents: [AGENTS.md](../AGENTS.md).

## Goal

Replace quran.pradha.id with a fast Go website and a real Android/iOS app for reading the Quran and learning tajweed, fully offline after the first sync.

## Decisions

| Topic | Decision | Status |
|---|---|---|
| Server database | None in v1. PostgreSQL arrives with accounts or sync | Recommended |
| Web | Go standard library, `html/template`, Tailwind CSS v4, small TypeScript modules | Recommended |
| Mobile | Flutter, no WebView | Depends on Phase 0 |
| Arabic text | Tanzil Uthmani 1.1, 604 Madinah pages | **Confirmed**: [0001](decisions/0001-madinah-text.md) |
| Font | Reader's choice: bold (Old Madina) or light (New Madina) | **Confirmed**: [0004](decisions/0004-bold-and-light.md) |
| Page layout | 15 lines, older Madinah edition | **Confirmed**: [0003](decisions/0003-page-layout.md) |
| Quran rendering | Pre-shaped glyphs on web and mobile | Proposed: [0002](decisions/0002-pre-shaped-glyphs.md) |
| Price | Free, no ads | **Confirmed** |
| First store | Google Play, then App Store | **Confirmed** |
| Tajweed | Reviewed annotation data, never runtime guesses | Recommended |
| Languages | Indonesian and English | Keep |

Today's site shows Indonesian-style spelling, so regular readers will notice the change. Indonesian Mushaf Standard can become a second edition once LPMQ provides text and permission.

## Architecture

```text
content/ (sources + lessons) -> cmd/build-content -> validated release
                                                      |-- web data   -> Go server
                                                      `-- app packs  -> Flutter app
```

```text
cmd/server/          web server
cmd/build-content/   import, validate, build packs
internal/quran/      content model, lookup, search
internal/web/        handlers, templates, assets
content/sources/     pinned originals with checksums and licences
content/tajweed/     remapped marks and reviewed corrections
content/lessons/     lessons in id/ and en/
mobile/              Flutter app
docs/                research, plan, decisions
```

### Content packs

- Packs: `core` (text, pages, tajweed), one per translation, `lessons`, `fonts`; later, optional audio.
- A manifest lists each pack's version, size, SHA-256 and minimum app version. The manifest is signed.
- Pack files are immutable and served as static files.

### Mobile sync

1. On first launch, show the total size and ask to download.
2. Download all required packs, with progress and resume.
3. Verify signature and checksums, then switch to the new content in one step.
4. From then on, open from local storage without waiting for the network.
5. After an app update, or when online, check the manifest and fetch only changed packs.
6. If an update fails, keep the previous working content.

Bookmarks, notes and progress live in a separate database that content updates never touch. Large audio stays an optional download per surah.

## Phases

Each phase ends only when its exit checks pass.

### Phase 0: Prove the risky parts

- **Done:** browser test of 10 pages in two fonts and three engines. [Results](research/RENDERING.md).
- **Done:** the same pages in Flutter on a real Android phone; letters and colours match the reference.
- **Done:** slow frames during page turns removed on a mid-range phone. Repeat on a low-end phone.
- **Done:** waqf and saktah signs no longer overlap letters in DigitalKhatt. [Fix](research/RENDERING.md#waqf-and-saktah-signs).
- **Done:** real Safari on a Mac draws the test pages correctly. [Results](research/RENDERING.md#real-safari). An iPhone is needed before the iOS release.
- **Done:** the two marks missing from DigitalKhatt (11:41 and 12:11). [Fix](research/RENDERING.md#the-two-missing-marks); the ustadz must confirm it.
- **Done:** plain and coloured output match in joining, marks and spacing, in Chrome and on the phone. [Results](research/RENDERING.md#colours-and-shapes).
- **Done:** 15-line layout source found and matched to our text. [Decision 0003](decisions/0003-page-layout.md); compare sample pages with a printed mushaf.
- **Done:** old and new Madina fonts compared on 15-line pages. Readers can [choose either](decisions/0004-bold-and-light.md).
- **Done:** tanween with a small mim is readable (339 words).
- **Done:** 15-line pages drawn on the phone in both weights.
- **Done:** lines are filled with the fonts' own wide and narrow letters. [Results](research/FONTS-15-LINES.md#filling-the-lines).
- **Done:** tight bold lines reduced from 71 to 15, squeezed by at most 9%; the font has no narrower letters for these.
- Decide on staggered tanween (6,643 words). [Details](research/FONTS-15-LINES.md#problems-found).
- Name the ustadz who will review tajweed.

**Exit:** text, font and rendering method recorded in `docs/decisions/`.

### Phase 1: Content pipeline

- [x] Import pinned sources; fail on any checksum change.
- [x] Remap tajweed to the chosen text: all 60,057 marks placed. The 34 unmatched marks were a spelling difference ([how](../content/README.md)).
- [x] Build the `core` pack and manifest ([decision 0005](decisions/0005-content-packs.md)).
- [ ] Sign the manifest. Needs a key created and kept by the owner.
- [x] Translation packs from QuranEnc: Indonesian (334 KB) and English (323 KB), with all footnotes.
- [x] Page drawings for all 604 pages, bold (2.4 MB) and light (3.0 MB). [Loading time](decisions/0005-content-packs.md#loading-time) is measured on one phone. Surah headings are a decorated band with the Arabic and Latin names.
- [x] Review report grouped by rule: 60,057 marks as 21,012 different cases, 716 to check first.
- [ ] Reviewer checks the tajweed.

**Exit:** 114 surahs, 6,236 ayat and 604 pages; Arabic text byte-identical to source; no unmatched marks; the same input gives the same output; reviewer has signed off the tajweed.

### Phase 2: Web reader

- Reader, surah/juz/page navigation, search, translations, tajweed and waqf guides, themes, text size.
- Page turns follow the finger; neighbouring pages are already loaded.
- Keep existing URLs in both languages; add `robots.txt`, sitemap and metadata.
- Keep reading existing browser data: `quran_notes`, `lastReadPosition`, `quran_date_marks`, `quran_font_scale`.

**Progress (21 December 2026):** reader, navigation, translations, themes, text size, page turning, notes and last read are built. Text search was added on 22 December. A tajweed guide with each rule, its colour, counts and examples, but no explanations until a teacher checks them, was added the same day. A waqf signs page followed: signs named by their letters, with counts and examples. Date marks followed: a calendar page that reads and writes `quran_date_marks` in the old format, with Umm al-Qura Hijri dates from the browser. Later the same week: a two-page spread and side panel on wide screens, copy and share of ayahs, share images for links ([decision 0007](decisions/0007-share-images.md)), five QuranEnc translations chosen per language, a notes page, and the place of each ayah in its surah. Left: a screen reader test, real phones, and the Light pages over 50 KB.

**Exit:** a loaded page starts turning within one frame and finishes within 200 ms; reader HTML under 50 KB compressed; works with keyboard and screen reader; no old URL breaks.

### Phase 3: Mobile app

- Sync as described above, native reader, search, bookmarks, notes, last-read, settings.

**Progress (22 December 2026):** `mobile/` started ([decision 0008](decisions/0008-mobile-app.md)). Built: the website serves the packs with resume, the app downloads `core` and one page weight after showing the size, checks every file, switches in one rename and keeps `user/` untouched; pages are drawn natively and turned right to left; the last page is remembered. Tested without a device: offline reopen, interrupted download, damaged pack, failed update, preserved notes, and the ayah of every word on the required pages against the website. Not yet: notes, search, bookmarks, settings, translations, the signed manifest, and every check on a real phone.

**Exit, on real devices:** after one sync, airplane mode supports restart, all 604 pages, search and settings; an interrupted download resumes; a corrupted pack is rejected; an update preserves notes; opens to the last page within 2 seconds on a mid-range Android phone.

### Phase 4: Lessons

One set of lesson files serves the website and the app.

| Level | Topics |
|---|---|
| Foundation | Letters, forms, vowels; rebuilt from Iqra 1–2 |
| Beginner | Joining, tanwin, sukun, shaddah, basic madd; from Iqra 3–6 |
| Intermediate | Makharij, nun sakinah and tanwin, mim sakinah, qalqalah, lam and ra |
| Advanced | Sifat, all madd types, waqf and ibtida, hamzat wasl, special words in Hafs |

Each lesson has a goal, a short explanation, real ayah examples, practice, a quiz and saved progress. Audio follows once its licence is settled. Automatic pronunciation grading is not in v1.

**Now (22 December 2026):** `content/lessons.json` keeps the old site's 32 titles and addresses. The old lesson text was not copied: it holds hand-typed Quran phrases, and some examples do not show the rule (the idgham lesson has phrases without idgham). For the teacher to decide: the old title "Mad Wajib Munfasil" joins two names, and the page shows both madd muttasil and madd munfasil.

**Exit:** every published lesson is reviewed by a qualified teacher and works offline.

### Phase 5: Release

- Run the new site on a staging address and compare it with the old one.
- Switch nginx to the Go service; keep the old service ready for rollback.
- Release Android to testers, then Google Play. The App Store follows.
- Check current Google Play requirements before the test release.

**Exit:** old URLs checked against the current sitemap, rollback rehearsed, licences and credits visible on web and app.

Phases 3 and 4 can overlap once Phase 1 is complete.

## Not in v1

Accounts, cross-device sync, PostgreSQL, tafsir, social features, pronunciation grading, other qira'at.

## Decisions needed from the owner

1. Which ustadz will review the tajweed and lessons? An ustadz is planned but not yet named. Phase 1 cannot finish without this sign-off. Fame is not needed: look for strong tajweed in the Hafs reading (ideally an ijazah or sanad), familiarity with the Madinah mushaf, and time to check marks carefully. A second reviewer for difficult cases is a good safeguard.
