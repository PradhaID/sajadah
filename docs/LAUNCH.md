# Launch checklist: website

Replacing the old site at https://quran.pradha.id with the Go website. Written 22 December 2026.

## Ready

- Every old address opens: 74 paths from the live sitemap are tested (`TestOldPages`), in both languages.
- Old browser data is read in its old format: `quran_notes`, `lastReadPosition`, `quran_date_marks`, `quran_font_scale`. It stays only if the new site runs at the same address (`quran.pradha.id`), because browsers keep it per address.
- The old site had no service worker, so no visitor is stuck on a cached copy.
- Every icon and file the old site's pages linked still answers, under its old address: `/favicon.ico`, the five files under `/img/favicon/`, and `/img/favicon/site.webmanifest`, so phones that added the old site to the home screen keep working. The icons are the owner's new mark, made by `design/icons.sh`.
- Pages carry Open Graph and Twitter tags (title, description, address, language). There is no preview image yet: see the decisions below.
- `robots.txt`, canonical and language links, structured data, `llms.txt`, a styled 404, and `sitemap.xml`, an index that holds `sitemap-pages.xml`; the ayat are left out for now ([decision 0014](decisions/0014-search-and-ai.md)).
- Security headers: a strict Content-Security-Policy, `nosniff`, a referrer policy, no framing.
- `/healthz` prints the content version, for a host's health check.
- The terms (`docs/terms-2026-12-22.md`) say the host may record IP addresses. Nothing else is logged by the server.

## Release and deploy

On the Mac, after `go run ./cmd/build-content` and committing:

```bash
scripts/publish.sh v0.1.0
```

It builds and tests the Linux release, tags the commit, pushes, and attaches `sajadah-linux-amd64.tar.gz` and its checksum to a GitHub release.

On a server, the site lives in a clone of the repository. Deploy the newest release with:

```bash
ssh SERVER 'cd /app/web/quran.pradha.id && scripts/deploy.sh'
```

`deploy.sh` pulls the code, downloads the release for the processor (Intel/AMD or ARM; both give pages the same version, and `publish.sh` checks it), checks both checksums, switches the `current` link, restarts the site (the systemd user service `sajadah` if enabled, else pm2 if present), and switches back if `/healthz` does not answer within 10 seconds. It keeps the newest three releases. `SAJADAH_ADDR` sets the address (default `127.0.0.1:3022`). The site needs about 200 MB of memory. Put a proxy in front that adds HTTPS; once it works, the proxy should add `Strict-Transport-Security`.

The instabox test copy runs as the systemd user service `~/.config/systemd/user/sajadah.service` (address `0.0.0.0:8080`, restarts after a crash; logs: `journalctl --user -u sajadah`). The service cannot keep the box itself awake: on the free plan instabox pauses it when idle and after a maximum runtime, and its address does not accept a CNAME from another domain.

## Before switching the address

Decisions for the owner:

1. **Hosting.** Any host that runs one Linux binary: a small VPS, Fly.io, Railway, Render, or a container platform. No database.
2. **The tajweed review.** Every page says the colours have not been checked by an ustadz. Launch with that notice, or wait for the review (`build/review`).
3. **Preview image.** The old site used `featured-en.avif` and `featured-id.avif` for shared links. Reuse them (if they show nothing from the old content), or make new ones. Until then, shared links show text only.
4. **Lessons.** 32 lessons have a title, and 9 have examples, but none has an explanation yet. The old site had lesson text from an unknown source, which may not be copied. Launch with titles and examples, or wait.

Still to test:

- [ ] Real Safari on an iPhone, and a cheaper Android phone.
- [ ] A screen reader (VoiceOver and TalkBack) on the reader, search, notes and calendar.
- [ ] The release on the chosen host: `/healthz`, a page turn, search, settings, over HTTPS.
- [ ] The Phase 2 size goal: 100 of 604 Light pages are over 50 KB compressed (up to about 70 KB). Bold, the default, is under it.

## Switching

1. Run the release on the new host under a test address, kept out of search engines (a password at the proxy, or an `X-Robots-Tag: noindex` header), because its pages name `quran.pradha.id` as their address. Check the list above there.
2. Lower the DNS time-to-live for `quran.pradha.id` a day before.
3. Point `quran.pradha.id` at the new host. Keep the old site running until traffic has moved.
4. Check `/healthz`, `/`, `/id`, `/2:255`, `/id/learning`, `/sitemap.xml` on the real address.
5. Send the sitemap to Google Search Console.

To roll back, point the DNS back to the old site. The new site writes browser data in the old format, so going back loses nothing.
