# Sajadah

A free Quran reader with tajweed colours, in Indonesian and English, with no ads. Later: prayer times, qibla and how to pray.

- Website: https://quran.pradha.id (Go, server-rendered, works without JavaScript for reading)
- App: a native Flutter app for Android first, working offline after its first sync (not started)

**Status:** the website is built. The tajweed colours have **not yet been checked by an ustadz**: compare with a printed mushaf, and report mistakes in the issues.

## Quran text and data

The Quran text is never typed or edited here. It comes unchanged from pinned files in [`content/sources/`](content/sources), each recorded with its version, checksum and licence in [`content/sources.json`](content/sources.json):

| Content | Source | Licence |
|---|---|---|
| Arabic text | Tanzil Uthmani 1.1, tanzil.net | CC BY 3.0, verbatim copies only |
| Tajweed marks | cpfair/quran-tajweed, moved to match the text | CC BY 4.0 |
| Page layout | DigitalKhatt | MIT |
| Fonts | DigitalKhatt Old Madina and Madina fonts | SIL OFL 1.1 |
| Translations | Indonesian (Ministry of Religious Affairs) and English (Saheeh International), via QuranEnc.com | QuranEnc terms: no changes, publisher and version shown |

These keep their own licences. The MIT licence in [`LICENSE`](LICENSE) covers the code only.

## Build and run

Needs Go, Node.js, and Python 3 for the page drawings. See [AGENTS.md](AGENTS.md) for the rules and every check.

```bash
go run ./cmd/build-content
npm install && npm run build
go run ./cmd/server          # http://localhost:8080
```

Releases and deployment: [docs/LAUNCH.md](docs/LAUNCH.md).
