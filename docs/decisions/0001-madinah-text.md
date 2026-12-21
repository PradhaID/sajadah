# 0001: Madinah text as the default

Date: 2026-12-21. Status: accepted by the project owner.

## Context

The old site shows Indonesian-style spelling with no recorded source. Tanzil Uthmani 1.1 has a clear source, licence and matching tajweed data. Reuse terms for the Indonesian Mushaf Standard were not found.

## Decision

Use Tanzil Uthmani 1.1, unmodified, with the 604-page Madinah page divisions, on web and mobile.

## Consequences

- Text from the old site and MongoDB is not migrated.
- Regular readers will notice different spelling; explain this at release.
- Tajweed marks must be remapped to this exact version.
- Tanzil's notice and a link to tanzil.net must appear on web and app.
- Indonesian Mushaf Standard may be added later as a second edition, with LPMQ's text and permission.

## Confirmed again, 2026-12-21

The owner compared the app with an Indonesian 15-line mushaf, which uses different spelling and waqf signs, and chose to keep the Madinah text only. Indonesian text is not part of version 1. Adding it later would need its own licensed source, tajweed data and ustadz review.
