# 0012: Qibla compass in the app

Date: 2026-12-23. Status: built in the app; not reviewed by an ustadz.

## Decision
- **Direction**: the first bearing of the great circle (shortest way) to the Kaaba at 21.42251, 39.82619, on a round earth, in `mobile/lib/prayer/qibla.dart`. The test compares it with a second calculation all over the globe.
- **Compass**: Android's rotation vector sensor in `Compass.kt`, or the geomagnetic one without a gyroscope, turned for the screen's rotation. No package. It runs only while the screen is open.
- **True north**: Android's `GeomagneticField` gives the difference from magnetic north for the place and date.
- The place is the one saved for prayer times ([0011](0011-prayer-times.md)), so it works without internet.
- "Facing" starts within 3 degrees and ends beyond 5, with one short vibration.
- The screen asks to hold the phone flat above 45 degrees of tilt, and to calibrate when Android reports low accuracy. A phone without the sensor gets a still drawing with north at the top.

## Consequences
- A phone compass can be some degrees off, and more near magnets and steel; the screen says so.
- iOS has no `sajadah/compass` channel yet.
