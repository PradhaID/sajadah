# 0015: Prayer times on the website

Date: 23 December 2026. Status: accepted; not reviewed by an ustadz.

## Context

The app has prayer times (decision 0011). The website needs them too, also for readers who do not share their location, and in a form that search engines and AI assistants can read.

## Decision

- **`/prayer-times`** has a button for the reader's own location and a list of 45 Indonesian cities from Banda Aceh to Merauke. The browser asks for the location only after a tap. When it is refused, the page says so and leads to the cities.
- **`/prayer-times/{city}`** is written by the server: today and the next 30 days by the city's own clock. It works without JavaScript. The script adds the next prayer and the time left.
- **The reader's location never leaves the browser.** `internal/web/src/prayer.ts` does the calculation there and keeps the place to about 100 metres, the method and the last city in `localStorage` (`sajadah_prayer`). There is no place name, as looking one up would send the position to a third party.
- **Three copies of one calculation:** Dart (app), TypeScript (browser, all seven methods) and Go (`internal/prayer`, only the rule fitted to Kemenag). All are tested against the same Kemenag sample, within one minute.
- **Searches:** Indonesian city titles say "Jadwal Sholat", the usual spelling in searches; the page also says shalat, and "dan sekitarnya" with how much the time moves with distance. The site's search box opens the city's page for "jadwal sholat hari ini bandung", with other spellings and names (Aceh, Solo, Jogja, Bali). Words that may be a search of the Quran, such as "waktu shalat", stay a search with a link to the times.
- **City positions** are from Wikidata (CC0), read 2026-12-23; each city keeps its entry number. Time zones are fixed: Indonesia has no summer time.
- The first method follows the browser's time zone, as there is no country to ask for.
- `Permissions-Policy` allows location for this site only, and switches off camera and microphone.

## Consequences

- A change to the calculation must be made in three places. `internal/prayer/testdata/kemenag_2026.json` is a copy of the app's sample.
- No notifications, adjustments in minutes or qibla on the website.
- Times can differ by a minute between a city's page and a reader's own location in it.
