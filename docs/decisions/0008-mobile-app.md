# 0008: The mobile app's storage, sync and drawing

Date: 2026-12-22. Status: proposed, first part built.

## Context

Phase 3 needs a native Flutter app that works in airplane mode after one download, never loses notes to a content update, and draws the same pages as the website ([0002](0002-pre-shaped-glyphs.md), [0005](0005-content-packs.md)). The website now serves the packs at `/packs/manifest.json` and `/packs/<file>`, only the files the manifest names, with Range support so a download can resume.

## Decision

**Project.** `mobile/`, application id `id.pradha.sajadah`. The id is permanent once on Google Play, so the owner must agree to it before the first upload.

**Storage**, inside the app's support folder:

| Path | Holds | Touched by sync |
|---|---|---|
| `content/packs/<file>` | packs, named by hash, never changed once written | yes |
| `content/current.json` | the manifest in use | replaced in one rename |
| `content/previous.json` | the manifest before it, kept until the new one has opened | yes |
| `content/staging/` | downloads in progress (`.part` files) | yes |
| `user/` | notes, bookmarks, settings (later a SQLite file) | **never** |

**Sync.**
1. Fetch the manifest. Refuse a `format` or `min_app` above the app's.
2. For each wanted pack that is not already present, download into `staging/<file>.part`, resuming with `Range` from its size.
3. Check the size and SHA-256 of every file. A bad file is deleted and the sync fails; the content in use stays.
4. Move checked files into `packs/`, then write `current.json.tmp` and rename it over `current.json`. This rename is the switch.
5. Only after the new content opens are packs that neither `current.json` nor `previous.json` name deleted.

The app downloads only what the reader needs: `core` and the chosen page weight. On first launch it shows the size and waits for the reader to agree.

**Signing.** The manifest is not signed yet: no key exists, and only the owner may create it. The Ed25519 check will be added with a throwaway test key before the first tester release. Until then the app trusts the manifest over HTTPS.

**Drawing.** Ported from `internal/web/drawing.go`: the same layout numbers (`unit` 992, first line 100, line step 132, below 80, side 20, all in shares of the text width) and the same word arrays `[glyph, dx, dy, rule]`. Each line is moved by its `left` and stretched by its `scale`. Colours come from the pack head, by rule. Packs are unpacked and parsed on a background isolate; outlines become `Path`s on the main thread, one page at a time, because Flutter allows that only there. Surah headings use the Arabic name from the core pack as a title, as the website does. Quran text is never drawn from a font.

**Dependencies.** Two packages, both from the Dart team:
- `crypto` 3.0.8: SHA-256. Dart's own libraries have no hash.
- `path_provider` 2.1.7: the app's own folders on Android and iOS.

HTTP and gzip come from `dart:io`.

## Consequences

- Content code in `lib/content/` imports no Flutter, so `flutter test` checks it against the real `build/content` packs and a local test server.
- A test compares the ayah of every word on the required pages with a fixture written by a Go test, so the two readers cannot drift apart.
- Debug builds allow plain HTTP, for a phone reaching the computer through `adb reverse`. Release builds do not.

## 2026-12-31: a changed phone language
Without a chosen translation the app uses the standard one of the phone's language. When that language changes while the app is closed, the translation already on the phone is used until the new one has been downloaded in the background. Before this the app showed the first download again, and was unusable offline.
