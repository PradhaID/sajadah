# 0014: Search engines and AI assistants

Date: 23 December 2026. Status: accepted; website only.

## Context

The site had a sitemap, canonical and language links, but Quran pages had no heading and almost the same description, ayah addresses were in no sitemap, `/2` and `/2:1` were duplicates, and nothing described the content to machines.

## Decision

- **One address for the same content:** the first ayah of a surah names the surah's address as canonical. Every other ayah names itself. A slash at the end redirects.
- **Titles and descriptions** differ for every page. An ayah's description quotes its translation whole with its source, up to 300 characters; a longer one is not cut, but left out.
- **Indonesian surah names** (Al-Baqarah, not Al-Baqara) come from the pinned Indonesian Wikipedia article already in `content/sources` (CC BY-SA 4.0). `internal/web/surah-names-id.json` is made from it (`UPDATE_NAMES=1 go test ./internal/web -run TestIndonesianNames`), and a test compares them. They are on the website only: putting them in the core pack would change every content pack.
- **Sitemaps:** the main pages and the 6,122 ayah addresses in each language are separate files, so a search console counts them apart. There is no `lastmod`, because we do not record a true date for each page.
- **Structured data** (schema.org, JSON-LD): site and publisher, breadcrumbs, surahs, and lessons with an explanation. It claims only what the page shows, and no reviews or ratings.
- **`llms.txt`** lists the addresses, sources and lessons, and says that the tajweed is not checked. Google says it does not use this file; it costs nothing and other assistants may read it.
- **Plain text** (added with decision 0015): `/{surah}.md` and `/{surah}:{ayah}.md`, also under `/id`, hold the text, translation, footnotes and sources without the page drawings. Each names the normal page as canonical, and the page names it as its alternate.
- **`robots.txt`** says `Content-Signal: search=yes, ai-input=yes`: search and answers may use the pages. Nothing is said about training models, which is the owner's choice.

## Consequences

- Ayah pages on the same printed page share most of their text, so a search engine may choose to index only some. The ayah sitemap's count in Search Console will show this.
- The Indonesian site shows these spellings everywhere; the English site and the app keep the Tanzil ones.
- Not done, because they need the owner's accounts: Google Search Console, Bing Webmaster Tools and IndexNow.
