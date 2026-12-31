# 0009: Lesson explanations from Wikipedia, waiting for the ustadz

## Context

The 32 lessons had titles only. The owner chose to fill them from an openly licensed source, to be checked later by
the ustadz, rather than wait for the ustadz to write them. No open source covers every topic: the ministry's school
books are copyrighted, Wikibooks has no tajweed book, and the open articles are short and sometimes contradict
themselves.

## Decision

- Explanations are adapted from pinned revisions of Indonesian and English Wikipedia articles (CC BY-SA 4.0), kept in
  `content/sources/wikipedia/` and recorded in `sources.json` with revision, checksum, link and licence.
- Each block in `lessons.json` (`explain`) has both languages, the articles it comes from (`from`) and, in
  `translated`, the language that was translated from the other language's article.
- Adapting means shortening and rewording what the article says. Points an article contradicts or does not support
  are left out, not settled: the length of mad wajib muttasil (4–5 or 6), the claim about mad lazim mukhaffaf kilmi,
  the preferred length of mad 'aridh, the levels of qalqalah (two in the Indonesian article, three in the English),
  and the waqf sign qaf-lam-ya, which the articles do not describe. The ustadz decides these.
- Only the waqf signs found in the Madinah text, whose meaning the article gives, are explained.
- No Arabic word from an article is used. The build refuses an explanation containing an Arabic word (a single
  letter is allowed). Examples stay ayah references to the pinned Quran text.
- The first 20 lessons were filled this way. On 31 December 2026 the owner asked for the other 12 too: the seven
  Iqra 1 lessons come from the articles on the Arabic alphabet, "Tasydid with different vowels" from "Shaddah", and
  "Full Verse Recitation" from "Tartil" and "Tilawah". "Words with Sukun" and the two practice lessons only repeat what
  their level already explains, from the same articles. The sentences that tell the reader what a drill shows are the
  project's own.
- Every lesson page with an explanation says it is not checked by the ustadz, names and links each source revision,
  and says the explanation is shortened, reworded and under CC BY-SA 4.0.

## Consequences

- The lesson explanations are CC BY-SA 4.0, whatever licence the code has. Anyone may reuse them on the same terms.
- New sources change the core pack's credits, so the core hash changes and the pages must be drawn again.
- When the ustadz reviews a lesson, the change and the reviewer should be recorded, and the "not checked" notice
  removed for that lesson only.

## Tracing font (app)

The app's hijaiyah tracing draws single letters with DigitalKhatt madinafont 7f72a13 (SIL OFL 1.1).
`mobile/assets/fonts/madina.otf` is `content/sources/fonts/madina.woff2` unpacked to OpenType with fontTools, with no
change to its glyphs; SHA-256 `d118faf75287e3cf61bbc2330d17149c9d3ed59c829b75fe431b48ab1538636c`. Its licence is
beside it. Quran text is never set in this font.
