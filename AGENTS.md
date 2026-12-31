# Sajadah: agent guide

Sajadah: Quran reading and tajweed learning first, later prayer times, qibla and how to pray. A Go website (quran.pradha.id) and a native Flutter app.

**Status:** Phase 2 (web reader) in [docs/PLAN.md](docs/PLAN.md). Built: all Phase 1 content (see [content/README.md](content/README.md)) and the first part of the website: reader, contents, translations, page turning, settings, notes, last read, text search, tajweed and waqf guides without explanations, and date marks ([decision 0006](docs/decisions/0006-web-reader.md)). Iqra 1 has the project's own reading drills ([decision 0010](docs/decisions/0010-iqra-1-drills.md)). Search and AI: [decision 0014](docs/decisions/0014-search-and-ai.md). Prayer times on the website: [decision 0015](docs/decisions/0015-web-prayer-times.md); the calculation exists in Go, TypeScript and Dart, so change all three. Waqf explanations: [decision 0016](docs/decisions/0016-waqf-meanings.md), one text in `internal/web/waqf.json` copied to the app by its test. All 32 lessons have explanations adapted from pinned Wikipedia revisions (CC BY-SA, not reviewed; [decision 0009](docs/decisions/0009-lesson-explanations.md)). Live at quran.pradha.id. The tajweed is **not reviewed**. The Flutter app in `mobile/` has begun ([decision 0008](docs/decisions/0008-mobile-app.md)): first download, checked sync, the page reader, notes, bookmarks, copy and share of an ayah, search, settings, hijaiyah tracing for children, a left menu with Learn (lessons pack, downloaded in the background), Tajweed Guide, Waqf Signs, a Calendar (Hijri from Android ICU Umm al-Qura), Prayer Times ([decision 0011](docs/decisions/0011-prayer-times.md); calculated on the phone, Kemenag rule fitted, not reviewed; optional notifications from 60 days saved on the phone) and a Qibla compass ([decision 0012](docs/decisions/0012-qibla.md)), a khatam plan with a daily reminder ([decision 0017](docs/decisions/0017-khatam-plan.md); app only), a check for a newer version on Google Play (`Updates.kt`, `mobile/lib/ui/updates.dart`; Google's app-update library, works only for installs from Play), and the owner's redesign: Home screen, bottom tabs, new colours, logo and icon ([decision 0013](docs/decisions/0013-app-redesign.md); the website has the same colours, logo and header art; colours in `mobile/lib/ui/palette.dart` and `internal/web/src/app.css`, icon and art sources in `design/`). Read that and [docs/RESEARCH.md](docs/RESEARCH.md) before starting work. The Arabic text is Tanzil Uthmani 1.1 ([decision 0001](docs/decisions/0001-madinah-text.md)). Update this file when commands or status change.

## Quran content: absolute rules

1. **Never type, generate, correct or normalise Quran text.** It comes only from pinned files in `content/sources/`. This includes examples in lessons, tests and UI: reference an ayah (`2:255`) and load it.
2. Never apply Unicode normalisation or whitespace cleanup to displayed text. Use a separate copy for search.
3. Never copy text from the old site or MongoDB. Its source is unknown.
4. Never decide tajweed rules in application code. Use the annotation data.
5. Never "fix" a tajweed mark from your own knowledge. Record it for the human reviewer.
6. Tajweed offsets count Unicode code points, not bytes or UTF-16 units. They belong to one exact text version. Convert carefully in Go, TypeScript and Dart.
7. Show translations unmodified, with source and version.
8. Add no text, font, audio or translation without recording its source, version, checksum and licence.

9. Do not colour live Quran text with spans or the CSS Highlight API: letters disappeared or were miscoloured in [tests](docs/research/RENDERING.md). Use pre-shaped glyphs ([proposal 0002](docs/decisions/0002-pre-shaped-glyphs.md)).
10. A missing glyph is a build failure. Never let a fallback font fill it in.

If a content check fails, stop and report it. Do not weaken the check.

## Architecture rules

- No database server in v1. Do not add PostgreSQL unless the plan is changed for accounts or sync.
- Web: Go standard library first (`net/http`, `html/template`, `embed`), Tailwind CSS v4, small TypeScript modules. No SPA framework.
- The app is free with no ads. Android (Google Play) ships first.
- Mobile: Flutter with native-drawn screens. **No WebView, and no wrapper around the website.**
- The app must work in airplane mode after its first sync. No screen may wait on the network when local content exists.
- Verify content updates before switching to them, and switch in one step. Never let an update touch user data.
- Content packs are compressed JSON, shared by web and app ([decision 0005](docs/decisions/0005-content-packs.md)). SQLite is only for user data in the app.
- Lessons are shared content files, not code in the web or mobile app.
- Keep public URLs: `/{surah}`, `/{surah}:{ayah}`, `/learning/...`, and the same under `/id`.
- Keep browser storage keys: `quran_notes`, `lastReadPosition`, `quran_date_marks`, `quran_font_scale`.
- User-facing text exists in both Indonesian and English.

## Working method

- Work on one phase item at a time and check it against that phase's exit list.
- Record lasting technical decisions in `docs/decisions/NNNN-title.md`: context, decision, consequences.
- Prefer the standard library. Explain any new dependency.
- Do not commit, push or deploy unless asked. Never commit secrets or signing keys.
- For web UI work, use the `modern-web-guidance` skill.

## Required checks

| Change | Check |
|---|---|
| Go | `gofmt`, `go vet ./...`, `go test -race ./...` |
| TypeScript | `npm run build`, `npm test` |
| Content | Counts (114 / 6,236 / 604), text identical to source, every mark inside its ayah, repeatable build |
| Flutter | `dart format -l 120`, `flutter analyze`, `flutter test` |
| Arabic rendering | Before/after screenshots on real Android and iOS devices, Chrome and Safari |
| Sync | Offline restart, interrupted download, corrupt pack, failed update, preserved notes |

Rendering pages to always include: 1, 2, 19, 50, 187, 226, 236, 293, 440, 604, plus any page that previously broke.

Build content: `go run ./cmd/build-content`; after a content change also `python3 content/tools/draw_pages.py`, then build again. Iqra 1 drills: `venv/bin/python content/tools/iqra1.py` after a build, then build again. Output goes to `build/`, which is generated.

Run the app: `cd mobile && flutter test` (needs `build/content`). On a phone, with the website running locally: `adb reverse tcp:8080 tcp:8080`, then `flutter run --dart-define=CONTENT_URL=http://127.0.0.1:8080/packs/`. After a content change: `go test ./internal/quran -run TestMobileFixture -update`.

Run the website: `npm install` once, `npm run build` after changing `internal/web/src` or the templates, then `go run ./cmd/server` (http://localhost:8080). `internal/web/static/app.css` and `reader.js` are generated. The web tests need `build/content`.

Release: `scripts/publish.sh vX.Y.Z` builds, tests, tags and puts the Linux release on GitHub; on a server, `scripts/deploy.sh` pulls, downloads, checks and switches. `scripts/release.sh [GOOS] [GOARCH]` only builds `release/`. Launch steps and open decisions: [docs/LAUNCH.md](docs/LAUNCH.md).

Google Play: `scripts/bundle.sh` tests and builds the signed bundle; it needs the owner's upload key. Steps, form answers and store files (`store/`): [docs/PLAY.md](docs/PLAY.md).

Report what you actually ran. Say plainly when a device or check was unavailable.

## Old project

`git@github.com:PradhaID/quran-next.git` is reference only for features, URLs and design. Do not port `src/lib/tajweed.ts`: it has known errors listed in the research.
