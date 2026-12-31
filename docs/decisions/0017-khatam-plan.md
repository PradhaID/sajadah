# 0017: Khatam plan in the app

Date: 31 December 2026. Status: chosen by the owner; built in the app, not on the website.

## Context

Compared with nine other apps ([founder/offer.md](../../founder/offer.md)), Sajadah had no help to finish the Quran. Ramadan begins about 8 February 2027.

## Decision

- **The plan:** a finish date and a first page (page 1, or the page open in the reader). Home, the menu and a page of its own show it.
- **Only a tap counts.** "Read up to here", under a page in the reader, moves the plan. Opening a page does not, because readers also look things up. The tap can be undone, and the last page read can be corrected in the plan.
- **Today's goal** is a page: what was read before today, plus the pages left divided by the days left (with today), rounded up. It stays the same while reading. Missed days spread over the rest. Past the finish date, everything left is for today and the app offers a new date.
- **Storage:** `user/khatam.json`, with the furthest page of each day, written in one step. Content updates never touch it. Days are the phone's calendar days, counted without hours, so summer time does not matter.
- **Reminder:** off until the reader turns it on, once a day at a chosen time, and not on a day whose pages are read. It is saved with the prayer notifications (decision 0011), 60 days ahead, and works without a place or prayer notifications. Android shows it under its own channel and number, so it does not replace a prayer notification. Its text has no page numbers, because they would be old after a missed day.
- **No streaks, badges or sharing:** reading the Quran is not a contest.
- **No date or time picker:** Flutter's are in English without another package, so there are buttons for a day and for 30 minutes.

## Consequences

- The privacy page names the plan and the reminder.
- A reader who does not open the app for 60 days gets no more reminders.
- A plan cannot begin on a later day, and ends at page 604 even when it began in the middle.
- iOS has no `sajadah/alerts` channel, so the reminder is hidden there.
