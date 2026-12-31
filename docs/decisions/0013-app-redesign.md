# 0013: App redesign

Date: 23 December 2026. Status: accepted by the owner; app first, then the website the same day.

## Context

The owner supplied a mockup, a palette, a logo and an app icon. The name stays Sajadah (the mockup said "Quran Pradha"), the app opens on Home, and the website follows once the app is settled.

## Decision

- **Four places:** Home, Quran, Qibla and Calendar, in a bar at the bottom. The left menu stays. The bar is hidden while reading, as a page needs the height for its fifteen lines; Back goes to Home.
- **Home:** next prayer, surah and juz lists, last page read, and learning, bookmarks, notes and writing.
- **Colours:** primary `#075640`, dark green `#064333`, gold `#C5A04B`, background `#F8F3E8`, surface `#FFFCF5`, text `#252B25`. Two are darker where they are small text, because the design's values are hard to read on the background (WCAG asks for 4.5:1): secondary text `#6B6A60` instead of `#77766B` (4.1:1), gold text `#8A6A1E` instead of `#C5A04B` (2.2:1). The design's gold is kept for lines and shapes.
- **Logo and icon:** the supplied images are about 500 pixels, so the mark was redrawn as vectors in `design/` in flat `#075640`, `#D5AD4F` and white. `design/icons.sh` makes the files; Android 8 and later use the vectors directly.
- **Headers** have a gradation of green, a star-and-cross pattern, and on Home, Qibla and Prayer Times also one mosque silhouette on the right, a crescent on the left, and lanterns. No calligraphy until the owner supplies an artwork with a clear source.
- **Scenery** (arch, mosques, lanterns, pattern) is drawn in code (`mobile/lib/ui/scene.dart`): no image files to license.

## Left out of the mockup

- "Your Daily Progress, 3 of 5 juz": the app had no reading goal (since [decision 0017](0017-khatam-plan.md) it has a khatam plan, on its own card). The ring shows the last page read out of 604.
- The calligraphy above "Read & Explore": it was part of the picture, without a source or licence.

## Consequences

- The website has the same colours (`internal/web/src/app.css` `@theme`), logo, icons and header art. A colour is changed in both places. `design/icons.sh` makes the website's icons too, and `design/web.py` draws its pattern and scene with the shapes of `scene.dart`.
- Share images (decision 0007) keep their cream paper, with one very pale mosque behind the text and the logo. A green ground with lanterns was tried in v0.15.0 and taken back: it made the ayah look cramped.
- On the website the scene is on the home page only; the reader's bar has the gradation without the pattern, so nothing competes with the page. The layout (left sidebar, no bottom bar) and the site's name stay as they were.
- The dark theme is not in the mockup; it keeps its earlier colours with the new layout.
