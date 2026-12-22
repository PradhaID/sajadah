# 0007: Share images for ayah links

## Context

A shared ayah link (WhatsApp, Facebook, X, Telegram) shows a preview image if the page names one in `og:image`. The old site used one fixed image. Readers asked for the shared ayah itself to show, as the old app did. Those services accept only PNG, JPEG or WebP, not SVG, so the image must be drawn as pixels.

The Arabic must keep the rules in `AGENTS.md`: the letters are the pre-shaped glyphs of the page packs (rule 9), never live text in a font, and a missing glyph is an error (rule 10). A translation in the image would need a Latin font (a new font to record, rule 8) and would often have to be cut short (rule 7).

## Decision

- `GET /share/{content}/{surah}-{ayah}.png` draws one ayah as a 1200×630 PNG. `{content}` is the content version, so an image never changes at its address and is sent with an immutable cache header.
- The image holds only the ayah's own glyphs from the Bold pack, in the page's tajweed colours, on the page's paper colour, and the site logo. The title and translation stay in `og:title` and `og:description`, unchanged and whole.
- The ayah's words are taken from its printed lines (one or two pages) and set again in rows that fill the image, right to left. Each word keeps its own glyph positions; only the space between words is new.
- If the ayah needs letters smaller than a set limit to fit, the image is the general site image instead. An ayah is never cut short.
- Paths are filled with `golang.org/x/image/vector`, the Go team's anti-aliased path rasteriser, and resized with `golang.org/x/image/draw`. The standard library has no path filling. This is the project's first dependency outside the standard library; it is maintained by the Go project, has no dependencies of its own, and runs only on the server.
- At most 2 images are drawn at once and the last 512 are kept in memory (about 30 MB at most), so a crawler cannot overload the shared server.

## Consequences

- Ayah pages carry `og:image` with its size and `twitter:card` `summary_large_image`. Other pages carry the general image.
- A content update changes every image address, so services fetch new images.
- The phone app does not use this: it shares a link and its own text.
