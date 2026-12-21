# Rendering test

Throwaway code for Phase 0. Results: [docs/research/RENDERING.md](../../docs/research/RENDERING.md).

Open `index.html` in a browser to compare fonts, colouring methods and layouts. Tajweed marks are **not reviewed**.

## Rerun

`DATA` needs `uth.txt`, `uth2017.txt`, `taj.json` and `meta.xml` from the sources in [RESEARCH.md](../../docs/RESEARCH.md).

```bash
python3 build.py DATA
```

```bash
python3 shape.py DATA OUT ../flutter_glyphs/assets
```

Run this one from a folder with `playwright`, `pixelmatch` and `pngjs` installed:

```bash
node /path/to/spikes/rendering/compare.mjs OUT chrome firefox webkit
```

## Files and licences

| File | Source | Licence | SHA-256 |
|---|---|---|---|
| `fonts/madina.woff2` | DigitalKhatt/madinafont at `7f72a13` | OFL 1.1 | `b618367035daf304c42e9808b1ea66d6074dc8766f4ec387b76aa35614a09877` |
| `fonts/oldmadina.woff2` | DigitalKhatt/oldmadinafont at `302ead4` | OFL 1.1 | `b106bc1eb7dc0156dd8fc3824223d5a34bf300432ad602198798d6a6a8c8e599` |
| `fonts/AmiriQuran.ttf` | aliftype/amiri 1.003 | OFL 1.1 | `e2a47644762d16bdfb6d33e0d8db8c6ff30beae84150ef5a705316bbd829455c` |
| `uth.txt` | Tanzil Uthmani 1.1 | CC BY 3.0, no changes | `7f30c647331a61100ebf24a80507dc0fcdd9f2df97f1312b5b2dfcb982a7f326` |
| `uth2017.txt` | Tanzil copy linked by cpfair | Tanzil terms | `abe6447a5d29bb126383ba9120628060cf96dc9ef5b402a506fc251f6ed0b9a2` |
| `taj.json` | cpfair/quran-tajweed | CC BY 4.0 | `151d616ad37a4cc21a80f20d5e1104c5b408375107ddd4d71247dea4c05ebf67` |
| `meta.xml` | Tanzil metadata | Tanzil terms | `8867c1d88191472adec9db694b3cd9f135b1a2ef580574d32cf888dcb22c5c7a` |

`pages.js` is generated from these files.
