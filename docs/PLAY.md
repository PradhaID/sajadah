# Google Play release

Written 31 December 2026, for version 1.0.0 (build 1). Google's rules were read that day; check them again if this waits.

## Ready in the repository

| What | Where |
|---|---|
| Name, short and full description | `store/id/*.txt` (default language), `store/en/*.txt` |
| Icon 512, banner 1024 x 500, screenshots: 8 phone, 6 for 7-inch and 6 for 10-inch tablets | `store/icon.png`, `store/{id,en}/banner.png`, `store/{id,en}/{phone,tablet-7,tablet-10}/` (made by `design/store.py`) |
| Signing setup | `mobile/android/app/build.gradle.kts` reads `mobile/android/key.properties` (never in git) |
| The bundle to upload | `scripts/bundle.sh`: checks, tests, builds, refuses the debug key; result in `build/play/` |

The app targets API 36, as Google requires for new apps since 31 August 2026, and its libraries support 16 KB memory pages.

## Steps for the owner

**1. Make the upload key**, once, in your own terminal. It asks for a password that only you should know. Keep the file and the password in a password manager as well.

```bash
mkdir -p ~/keys && keytool -genkeypair -v -keystore ~/keys/sajadah-upload.jks -alias upload -keyalg RSA -keysize 4096 -validity 10000
```

Then create `mobile/android/key.properties` yourself, with these lines and your password:

```
storeFile=/Users/YOU/keys/sajadah-upload.jks
storePassword=YOUR PASSWORD
keyAlias=upload
```

Leave Play App Signing on in the console: Google then holds the real app key, and a lost upload key can be replaced.

**2. Approve the app id** `id.pradha.sajadah`. It can never change after the first upload.

**3. Put the new privacy policy live** (it now says approximate location) by releasing the website, before sending the app for review.

**4. Build:** `scripts/bundle.sh`

**5. Play Console:** create the app (Indonesian default, app, free), upload the bundle to **internal testing** first, install it from Play on a real phone, then fill in the forms below.

**6. Closed test, if the account needs it.** A *personal* developer account made after 13 November 2023 must first run a closed test with at least 12 testers who stay in it for 14 days without a break. Google's page names only personal accounts, so an organisation account should not need it.

## Answers for the forms (App content)

Drafts from what the code does. The owner signs them, so read each one.

- **Privacy policy:** `https://quran.pradha.id/id/privacy`
- **App access:** everything is open, no login.
- **Ads:** no.
- **Category:** Books & Reference, or Education. **Contact email:** quran@pradha.id
- **Content rating questionnaire:** a reference or educational app; no violence, sex, gambling, purchases, user chat or shared user content. Location is not shared with other users.
- **Target audience: owner's decision.** Suggested: 13 and older. Choosing ages under 13 puts the app under Google's Families policy. The letter tracing can appeal to children, so Google may ask about it; the store text does not advertise to children.
- **News app, government app, financial features, health:** no to each.
- **Location:** only `ACCESS_COARSE_LOCATION`, only while the app is open. No background location. From 27 January 2027 precise location needs a written justification; the app does not ask for it.
- **Exact alarms:** `SCHEDULE_EXACT_ALARM` (the user turns it on), for prayer notifications and the daily khatam reminder. The app does not use the restricted `USE_EXACT_ALARM`.

**Data safety**

| Question | Answer | Why |
|---|---|---|
| Collects or shares data? | Yes, collects | The approximate position leaves the phone for the place name |
| Type | Location > Approximate location | Sent to Android's geocoder, usually Google, not to us |
| Shared? | No | The transfer follows the user's tap on "Use my location", with the reason shown above it. Google excludes that from sharing; read its definition on the form |
| Processed ephemerally? | No | We cannot vouch for how the map service keeps it |
| Required or optional? | Optional | Everything else works without it |
| Purpose | App functionality | |
| Encrypted in transit? | Yes | HTTPS to our site; the geocoder is Android's own |
| Way to ask for deletion? | No account and nothing on our server; uninstalling deletes it | |

Notes, bookmarks, settings and calendar notes stay on the phone, so they are not "collected".

## Before production

- [x] The tajweed review: the owner decided on 31 December 2026 to launch with the notice that no ustadz has checked it yet. The ustadz installs the app from Google Play and reviews it there; corrections follow as updates. Corrections to the tajweed data, translations and lessons reach phones as content packs, without a new Play version; the waqf texts and the app's own words need one.
- [ ] Install from the internal test on a real phone: first download, airplane mode, prayer notification, qibla.
- [ ] A phone that has a test build must uninstall it before installing from Play, because the signing key differs. That deletes its notes and bookmarks; write down any worth keeping.
- [ ] Terms and privacy read by the owner.

## Later versions

Raise both parts of `version:` in `mobile/pubspec.yaml` (`1.0.1+2`): the number after `+` must grow with every upload. Then `scripts/bundle.sh`.

To make the screenshots again: an emulator with the release build and a fake position, at the sizes named in `design/store.py`, one PNG for each name there, then `design/store.py RAW ROBOTO`.

## Updates inside the app

Each time it opens, the app asks Google Play for a newer version. If there is one, Home shows a card: Update, then
Install when the download is done. Without internet it shows nothing. It can only be tested with an install from Google
Play: put a build on internal testing, install it from there, upload one with a higher number after `+`, and open the app.
