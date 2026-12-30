# 0011: Prayer times in the app

Date: 2026-12-23. Status: built in the app; not reviewed by an ustadz.

## Context
Readers want prayer times for where they are, by the convention they follow, with minutes added or taken away to match their mosque. The app must work in airplane mode and has no trackers. The website got them later (decision 0015).

## Decision
- **Calculation** in `mobile/lib/prayer/times.dart`, without a library: the US Naval Observatory's approximate sun position, repeated until the time settles, rounded to a minute. The clock is the phone's own time zone.
- **Methods** (Fajr / Isha angles from https://praytimes.org/docs/calculation, read 2026-12-23): MWL 18/17, ISNA 15/15, Egypt 19.5/17.5, Umm al-Qura 18.5 and 90 minutes after Maghrib (120 in Ramadan), Karachi 18/18, Tehran 17.7/14 with Maghrib at 4.5. No extra minutes are added, unlike some libraries that add one to Dhuhr.
- **Kemenag** uses 20/18. The rest is *fitted*, not taken from an official document: the sun 1° below the horizon at sunrise and sunset, times rounded up plus 2 minutes (Dhuhr plus 3), sunrise rounded down minus 2, Imsak 10 minutes before Fajr. It was compared with Kemenag's 2026 schedule (through api.myquran.com) in five cities: about 96% of the times were equal and nearly all the others one minute apart. A sample of 15 days for each city is kept in `mobile/test/data/kemenag_2026.json`, and the test allows one minute. Kemenag's reference point for each city is not published there, so city centres were used. A regency far from its reference point can differ by more.
- **Asr** at one shadow length (Shafi'i, Maliki, Hanbali) or two (Hanafi).
- **Far from the equator**, Fajr and Isha are at most angle/60 of the night from sunrise and sunset (the "angle-based" rule of praytimes.org), and the screen says so. Times that do not exist show a dash.
- **Standard method** follows the country found, and the language before that. A chosen method always wins.
- **Adjustments** are whole minutes for each prayer, up to 60 either way, added after rounding.
- **Location** through Android's LocationManager in `Place.kt`, asked only on a tap, never in the background, kept to three decimals. Since 2026-12-31 only the approximate position is asked for (`ACCESS_COARSE_LOCATION`, about 2 km), and the place name starts at the district: 2 km moves the times by seconds and the qibla by far less than a compass can show, and from 27 January 2027 Google Play wants a written justification for the precise one. The last place is drawn at once; a new one is found afterwards.
- **Place name** through Android's Geocoder. It needs internet and sends the position to the phone's map service, usually Google. It is asked only when the place moved or has no name, and the coordinates show until then.
- **Notifications** (`Alerts.kt`, no package) are off until the reader turns them on, which is when Android 13 and later ask for permission. Each opening of the app, new position or changed setting saves 60 days of times on the phone, so an offline or unopened app has more than a month ahead; the last one asks to open the app. Only the next alarm is set, and it sets the one after it. They are set again after a restart, an app update or a changed clock. A notification more than 30 minutes late is not shown. Tapping one opens Prayer Times, over whatever screen was in use; Back returns there.
- **Exact alarms** use `SCHEDULE_EXACT_ALARM`, which Android 14 and later do not give by default. Without it the notification can be some minutes late, and the app says so with a button to the phone's setting. `USE_EXACT_ALARM` was not used, as Google Play keeps it for alarm clocks and calendars.
- Choices and place are in `user/prayer.json`, which content updates never touch.

## Consequences
- The privacy policy now covers location. The Play Data safety form must be answered with this lookup in mind.
- No adhan sound, widget or manual choice of a city yet. The notification uses the phone's own sound.
- After a journey the notifications keep the old place's times until the app is opened with location allowed. Without location permission there are no times.
- iOS has no `sajadah/place` channel yet, so the screen says the location was not found. It has no `sajadah/alerts` channel either.
