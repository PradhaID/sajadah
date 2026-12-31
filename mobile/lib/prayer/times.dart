import 'dart:math';

/// Prayer times worked out from the sun's position. See docs/decisions/0011-prayer-times.md for sources.
enum Prayer { imsak, fajr, sunrise, dhuhr, asr, maghrib, isha }

/// How a method turns exact times into printed minutes.
enum Rounding { nearest, kemenag }

/// A published convention: the sun's angles below the horizon at Fajr and Isha.
class Method {
  const Method(
    this.id,
    this.name,
    this.fajr,
    this.isha, {
    this.ishaMinutes,
    this.maghrib,
    this.horizon = 0.833,
    this.rounding = Rounding.nearest,
  });
  final String id, name;
  final double fajr, isha;

  /// Isha this long after Maghrib instead of at an angle; 30 minutes more in Ramadan.
  final int? ishaMinutes;

  /// Maghrib at this angle instead of at sunset.
  final double? maghrib;

  /// The sun's depth at sunrise and sunset.
  final double horizon;
  final Rounding rounding;

  bool get hasImsak => rounding == Rounding.kemenag;

  /// "20° / 18°", or "18.5° / +90 min".
  String get angles {
    String d(double a) => '${a == a.roundToDouble() ? a.toInt() : a}°';
    return '${d(fajr)} / ${ishaMinutes == null ? d(isha) : '+$ishaMinutes min'}';
  }
}

const methods = [
  // Fitted to a year of published times, not an official formula: decision 0011.
  Method('kemenag', 'Kemenag / SIHAT (Indonesia)', 20, 18, horizon: 1, rounding: Rounding.kemenag),
  Method('mwl', 'Muslim World League (MWL)', 18, 17),
  Method('isna', 'ISNA (North America)', 15, 15),
  Method('egypt', 'Egyptian General Authority of Survey', 19.5, 17.5),
  Method('makkah', 'Umm al-Qura University, Makkah', 18.5, 0, ishaMinutes: 90),
  Method('karachi', 'University of Islamic Sciences, Karachi', 18, 18),
  Method('tehran', 'Institute of Geophysics, University of Tehran', 17.7, 14, maghrib: 4.5),
];

Method methodOf(String? id) => methods.firstWhere((m) => m.id == id, orElse: () => methods[1]);

/// The usual method where the reader is, until they choose one.
String standardMethod(String? country) => switch (country) {
  'ID' => 'kemenag',
  'US' || 'CA' => 'isna',
  'EG' => 'egypt',
  'SA' => 'makkah',
  'PK' || 'IN' || 'BD' || 'AF' => 'karachi',
  'IR' => 'tehran',
  _ => 'mwl',
};

/// One day's times, in UTC. A prayer is missing when the sun never reaches its angle there on that day.
class DayTimes {
  const DayTimes(this.at, {this.estimated = false});
  final Map<Prayer, DateTime> at;

  /// Fajr or Isha was limited to a share of the night, as twilight lasts too long (or all night) this far from the equator.
  final bool estimated;
}

double _sin(double d) => sin(d * pi / 180);
double _cos(double d) => cos(d * pi / 180);

/// The sun's declination in degrees and the equation of time in hours (US Naval Observatory's approximate formula).
({double dec, double eq}) _sun(double jd) {
  final n = jd - 2451545.0;
  final g = 357.529 + 0.98560028 * n, q = 280.459 + 0.98564736 * n;
  final l = q + 1.915 * _sin(g) + 0.020 * _sin(2 * g), e = 23.439 - 0.00000036 * n;
  final ra = atan2(_cos(e) * _sin(l), _cos(l)) * 180 / pi / 15;
  return (dec: asin(_sin(e) * _sin(l)) * 180 / pi, eq: (q / 15 - ra + 12) % 24 - 12);
}

/// The times of the calendar day [date] at a place. [offset] is the clock's offset from UTC that day; it only decides
/// which solar day belongs to the date, near the date line. [adjust] adds minutes to a prayer after rounding.
DayTimes prayerTimes(
  DateTime date,
  double lat,
  double lng,
  Method method, {
  required Duration offset,
  int asrShadow = 1,
  bool ramadan = false,
  Map<Prayer, int> adjust = const {},
}) {
  final shift = ((12 - lng / 15 + offset.inMinutes / 60) / 24).floor();
  final midnight = DateTime.utc(date.year, date.month, date.day - shift);
  final jd = midnight.millisecondsSinceEpoch / 86400000 + 2440587.5;

  // All hours below are in UTC from [midnight]; they can be under 0 or over 24.
  double noonNear(double h) => 12 - lng / 15 - _sun(jd + h / 24).eq;
  final noon = noonNear(noonNear(12));

  // When the sun is at [altitude] before (-1) or after (1) noon. Repeated, as the sun moves on in the meantime.
  double? at(double altitude, int side) {
    var h = noon + side * 6;
    for (var i = 0; i < 4; i++) {
      final dec = _sun(jd + h / 24).dec;
      final x = (_sin(altitude) - _sin(dec) * _sin(lat)) / (_cos(dec) * _cos(lat));
      if (!(x.abs() <= 1)) return null;
      h = noonNear(h) + side * acos(x) * 180 / pi / 15;
    }
    return h;
  }

  final sunrise = at(-method.horizon, -1), sunset = at(-method.horizon, 1);
  final noonGap = (lat - _sun(jd + noon / 24).dec).abs();
  // No Asr when the sun does not rise above the horizon at noon.
  final asr = noonGap >= 90 ? null : at(atan(1 / (asrShadow + tan(noonGap * pi / 180))) * 180 / pi, 1);

  var estimated = false;
  final night = sunrise == null || sunset == null ? null : 24 - (sunset - sunrise);
  // At most angle/60 of the night away from sunrise or sunset (the "angle-based" rule of praytimes.org).
  double? twilight(double angle, int side) {
    if (night == null) return null;
    final edge = side < 0 ? sunrise! : sunset!, h = at(-angle, side), most = angle / 60 * night;
    if (h != null && (h - edge).abs() <= most) return h;
    estimated = true;
    return edge + side * most;
  }

  final fajr = twilight(method.fajr, -1);
  final maghrib = method.maghrib == null ? sunset : twilight(method.maghrib!, 1);
  final isha = method.ishaMinutes == null
      ? twilight(method.isha, 1)
      : maghrib == null
      ? null
      : maghrib + (method.ishaMinutes! + (ramadan ? 30 : 0)) / 60;

  final out = <Prayer, DateTime>{};
  void put(Prayer p, double? h) {
    if (h == null) return;
    final m = h * 60;
    final minute = switch (method.rounding) {
      Rounding.nearest => m.round(),
      Rounding.kemenag when p == Prayer.sunrise => m.floor() - 2,
      Rounding.kemenag => m.ceil() + (p == Prayer.dhuhr ? 3 : 2),
    };
    out[p] = midnight.add(Duration(minutes: minute + (adjust[p] ?? 0)));
  }

  put(Prayer.fajr, fajr);
  put(Prayer.sunrise, sunrise);
  put(Prayer.dhuhr, noon);
  put(Prayer.asr, asr);
  put(Prayer.maghrib, maghrib);
  put(Prayer.isha, isha);
  // Imsak is ten minutes before Fajr in the Indonesian schedule, and follows its adjustment.
  if (method.hasImsak && out[Prayer.fajr] != null) {
    out[Prayer.imsak] = out[Prayer.fajr]!.subtract(const Duration(minutes: 10));
  }
  return DayTimes(out, estimated: estimated);
}

const five = [Prayer.fajr, Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha];

/// The first of the five prayers after [now], given days in order (yesterday's Isha can be after midnight).
({Prayer prayer, DateTime at})? nextPrayer(DateTime now, Iterable<DayTimes> days) {
  ({Prayer prayer, DateTime at})? best;
  for (final d in days) {
    for (final p in five) {
      final t = d.at[p];
      if (t != null && t.isAfter(now) && (best == null || t.isBefore(best.at))) best = (prayer: p, at: t);
    }
  }
  return best;
}

/// The prayer whose time it is at [now], and when that ends: at sunrise for Fajr, otherwise at the next prayer, so
/// Isha lasts until Fajr. Null between sunrise and Dhuhr, which belongs to none of the five.
({Prayer prayer, DateTime? until})? currentPrayer(DateTime now, Iterable<DayTimes> days) {
  ({Prayer prayer, DateTime at, DateTime? sunrise})? last;
  for (final d in days) {
    for (final p in five) {
      final t = d.at[p];
      if (t == null || t.isAfter(now) || (last != null && t.isBefore(last.at))) continue;
      last = (prayer: p, at: t, sunrise: p == Prayer.fajr ? d.at[Prayer.sunrise] : null);
    }
  }
  if (last == null) return null;
  final sunrise = last.sunrise;
  if (sunrise != null && !sunrise.isAfter(now)) return null;
  return (prayer: last.prayer, until: sunrise ?? nextPrayer(now, days)?.at);
}
