# Research: rebuilding quran.pradha.id

Research date: 2026-12-21. Items marked **(unverified)** still need checking.

## 1. Do we need a database?

**No database server for v1.** The Quran, translations, tajweed and lessons are fixed content: they change only when we publish a release. Ship them as versioned files built from the repository.

| Place | Storage |
|---|---|
| Source of truth | Files in Git, checked by tests |
| Go web server | Content loaded into memory at startup |
| Mobile app content | Downloaded compressed JSON, read-only ([decision 0005](decisions/0005-content-packs.md)) |
| Mobile user data | Separate SQLite file: bookmarks, notes, progress |
| Web user data | Browser storage, as today |

SQLite here is a library inside the app, not a server to run.

A throwaway Go prototype with all 6,236 ayat, two translations and 60,057 tajweed marks, measured on the development Mac:

| Measure | Result |
|---|---|
| Complete content as JSON | 6.1 MB (1.5 MB gzip, 0.84 MB Brotli) |
| Load prepared content | 41 ms |
| Go heap after loading | 10 MB |
| Unindexed search of every ayah | about 2 ms |

**Add PostgreSQL only when we add a feature with shared, changing data:** accounts, cross-device sync, teacher/class features, or an online content editor. Quran content should stay in files even then.

## 2. What the current app does

Source: `PradhaID/quran-next` at `247db3a`, plus all 604 reader pages of the live site.

- **Too much database work.** `getPage` reads all 114 surah documents to find one page. A reader request does this for the current, previous and next page, then again for translations.
- **Slow page turns by design.** `SwipeNavigator` waits 350 ms before it starts navigation. Reader responses are `no-store`; measured time to first byte was 63–124 ms. The page does not follow the finger.
- **Heavy home page.** 2.5 MB of HTML, 679 KB gzipped.
- **No offline support.** There is no service worker.
- **Lessons.** Six Iqra levels, 32 lessons, written as TSX. No audio, exercises or progress.
- **SEO.** `/robots.txt` returns 404.
- **Worth keeping:** URLs such as `/2:255` and `/id/2:255`, 604-page layout, English/Indonesian, notes, last-read, waqf guide, Hijri calendar.

### Tajweed errors found

The old code guesses rules from nearby letters.

- **ح and خ are treated as ikhfa letters.** They are izhar letters. This wrongly colours **395 of 5,578** places, for example `مِنْ خَ` in 2:74.
- **Izhar mutlaq is ignored.** Words such as `الدُّنْيَا` are coloured as idgham in **125** places.
- Together these affect **469 ayat**.
- Missing: all madd types, ikhfa shafawi, idgham shafawi, lam shamsiyyah, hamzat wasl, silent letters.

These counts come from rerunning the old rules over the live text. They cover only these two errors, so they are a minimum.

### The live text has no recorded source

It uses Indonesian-style spelling (`اَللّٰهُ`) with Madinah page breaks. All ayat are present and every page number matches Tanzil's, but only 2 ayat are character-identical to Tanzil Uthmani. Different spelling is expected and is not itself an error. The problem is that we cannot verify the text against a known edition, and its history contains manual fixes. **Do not migrate it from MongoDB.**

## 3. Content sources

| Content | Recommended source | Terms and concerns |
|---|---|---|
| Arabic text | [Tanzil Uthmani 1.1](https://tanzil.net/download/) | [Verbatim copies only](https://tanzil.net/docs/text_license), with notice and link |
| Page/juz data | [Tanzil metadata](https://tanzil.net/res/text/metadata/quran-data.xml) | Page starts only, no line breaks |
| Tajweed | [cpfair/quran-tajweed](https://github.com/cpfair/quran-tajweed) | CC BY 4.0; no longer maintained; needs scholar review |
| Indonesian | [QuranEnc, indonesian_affairs](https://quranenc.com/en/browse/indonesian_affairs) 1.0.1, chosen by the owner over `indonesian_complex` | Unmodified, name publisher and QuranEnc.com, show version, report mistakes, keep updated, no inappropriate advertisements |
| English | [QuranEnc, Saheeh International](https://quranenc.com/en/browse/english_saheeh) 1.1.2 | Same terms |

Tanzil's own [translations](https://tanzil.net/trans/) are for non-commercial use only, so they are not the first choice.

### Tajweed data trap

The published offsets match a [2017 copy of the text](https://github.com/cpfair/quran-tajweed/files/7281388/quran-uthmani.txt), which has no waqf marks. Using them directly on Tanzil 1.1 fails silently: 11,133 marks landed on an impossible letter across the three rules I could check mechanically.

Automatic remapping works: of 60,057 marks, 59,283 match exactly, 740 match on letters, and 34 (all `madd_2`) need manual handling. Script: [align_tajweed.py](research/align_tajweed.py).

This proves position, not correctness. Rules that cross a waqf mark need particular review.

### Fonts

| Font | Finding |
|---|---|
| [DigitalKhatt Madina](https://github.com/DigitalKhatt/madinafont) | OFL 1.1, actively developed, 808 KB WOFF2. **First candidate** |
| [Amiri](https://github.com/aliftype/amiri) | OFL 1.1. Fallback; confirm its Quran font covers our text |
| KFGQPC Hafs (current) | A [published licence copy](https://scancode-licensedb.aboutcode.org/kfgqpc-uthmanic-script-hafs.LICENSE) forbids reproduction or modification without written approval. Avoid until permission is confirmed |
| QCF V4 tajweed | [QUL says it is disabled](https://qul.tarteel.ai/docs/glyph-based) during proofreading. Avoid for now |
| LPMQ Isep Misbah | Indonesia's standard Quran font. Download and reuse terms not found **(unverified)** |

Tested in browsers on 2026-12-21: DigitalKhatt lacked two marks (now solved), Amiri Quran covers everything. See [RENDERING.md](research/RENDERING.md).

## 4. Mobile app

Requirement: a **real mobile application**, not a web wrapper. It downloads everything on first launch and after updates, then works fully offline.

**Recommendation: Flutter**, one codebase for Android and iOS, drawing its own screens without a WebView.

**Main risk: coloured Arabic.** [One developer reports](https://www.codeiva.com/updates/how-we-fixed-arabic-diacritic-rendering-in-a-flutter-quran-app-without-webview) that colouring letters separately in Flutter breaks joining. I found no official confirmation. Tarteel also [describes overlap problems at joins](https://tarteel.ai/blog/from-page-to-screen-rethinking-quran-rendering-for-the-digital-age/). Our [browser test](research/RENDERING.md) found similar faults in browsers, so pre-shaped glyphs are now the proposed method.

If it fails, shape the text once in the build pipeline with HarfBuzz and have the app draw the glyphs with per-glyph colours. If that also fails, use Swift and Kotlin.

Apple's [review guidelines](https://developer.apple.com/app-store/review/guidelines/) affect us twice:

- 4.2 requires more than a repackaged website. Native reading and lessons address this.
- 4.2.3 requires stating the download size and asking before a first-launch download.

This Mac has Flutter 3.50.1 using Java 17, and a test Android build succeeded on 2026-12-21. Full Xcode is still needed for iOS.

## 5. Not yet researched

- Recitation audio: licences, reciters, word timing
- Indonesian Mushaf Standard text and permission from LPMQ
- Google Play requirements
