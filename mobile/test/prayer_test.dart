import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sajadah/prayer/alerts.dart';
import 'package:sajadah/prayer/settings.dart';
import 'package:sajadah/prayer/times.dart';
import 'package:sajadah/words.dart';

void main() {
  test('Kemenag: within a minute of the published times, and mostly equal', () {
    final data = jsonDecode(File('test/data/kemenag_2026.json').readAsStringSync()) as Map<String, dynamic>;
    var same = 0, all = 0;
    for (final c in (data['cities'] as List).cast<Map<String, dynamic>>()) {
      final offset = Duration(hours: c['offset'] as int);
      for (final row in (c['days'] as List).map((r) => (r as List).cast<String>())) {
        final t = prayerTimes(
          DateTime.parse(row[0]),
          (c['lat'] as num).toDouble(),
          (c['lng'] as num).toDouble(),
          methodOf('kemenag'),
          offset: offset,
        );
        expect(t.estimated, isFalse);
        for (final p in Prayer.values) {
          final local = t.at[p]!.add(offset);
          expect(local.toIso8601String().substring(0, 10), row[0]);
          final hm = row[p.index + 1].split(':').map(int.parse).toList();
          final off = local.hour * 60 + local.minute - hm[0] * 60 - hm[1];
          expect(off.abs(), lessThanOrEqualTo(1), reason: '${c['name']} ${row[0]} ${p.name}');
          all++;
          if (off == 0) same++;
        }
      }
    }
    expect(all, 5 * 5 * 3 * 7);
    expect(same / all, greaterThan(0.9));
  });

  // From the adhan library 4.4.6 (MIT) with its own minute adjustments set to zero.
  test('the other methods agree with an independent library within a minute', () {
    for (final (method, lat, lng, offset, ramadan, times) in [
      (
        'isna',
        40.7128,
        -74.006,
        -4,
        false,
        '2026-06-21T07:45 2026-06-21T09:25 2026-06-21T16:58 2026-06-21T20:58 2026-06-22T00:31 2026-06-22T02:11',
      ),
      (
        'isna',
        40.7128,
        -74.006,
        -5,
        false,
        '2026-12-21T10:54 2026-12-21T12:17 2026-12-21T16:54 2026-12-21T19:14 2026-12-21T21:32 2026-12-21T22:54',
      ),
      (
        'makkah',
        21.4225,
        39.8262,
        3,
        false,
        '2026-03-20T02:09 2026-03-20T03:25 2026-03-20T09:28 2026-03-20T12:53 2026-03-20T15:32 2026-03-20T17:02',
      ),
      (
        'egypt',
        30.0444,
        31.2357,
        3,
        false,
        '2026-09-01T02:02 2026-09-01T03:32 2026-09-01T09:55 2026-09-01T13:28 2026-09-01T16:18 2026-09-01T17:38',
      ),
      (
        'mwl',
        41.0082,
        28.9784,
        3,
        false,
        '2026-10-05T02:33 2026-10-05T04:05 2026-10-05T09:53 2026-10-05T13:06 2026-10-05T15:40 2026-10-05T17:06',
      ),
    ]) {
      final want = times.split(' ').map((s) => DateTime.parse('${s}Z')).toList();
      final t = prayerTimes(
        DateTime.parse(times.substring(0, 10)),
        lat,
        lng,
        methodOf(method),
        offset: Duration(hours: offset),
        ramadan: ramadan,
      );
      final got = [for (final p in Prayer.values.skip(1)) t.at[p]!];
      for (var i = 0; i < 6; i++) {
        expect(got[i].difference(want[i]).inMinutes.abs(), lessThanOrEqualTo(1), reason: '$method $times $i');
      }
      expect(t.at[Prayer.imsak], isNull);
    }
  });

  DayTimes day(
    DateTime d,
    double lat,
    double lng,
    String m, {
    int offset = 0,
    int shadow = 1,
    bool ramadan = false,
    Map<Prayer, int> adjust = const {},
  }) => prayerTimes(
    d,
    lat,
    lng,
    methodOf(m),
    offset: Duration(hours: offset),
    asrShadow: shadow,
    ramadan: ramadan,
    adjust: adjust,
  );

  test('far north: long twilight is limited, and a sun that never sets or rises leaves times out', () {
    final june = day(DateTime(2026, 6, 21), 60, 10, 'mwl', offset: 2);
    expect(june.estimated, isTrue);
    expect(june.at, hasLength(6));
    final a = june.at;
    expect(a[Prayer.fajr]!.isBefore(a[Prayer.sunrise]!), isTrue);
    expect(a[Prayer.isha]!.isAfter(a[Prayer.maghrib]!), isTrue);
    final midnightSun = day(DateTime(2026, 6, 21), 70, 20, 'mwl', offset: 2);
    expect(midnightSun.at.keys, unorderedEquals([Prayer.dhuhr, Prayer.asr]));
    final polarNight = day(DateTime(2026, 12, 21), 75, 20, 'makkah', offset: 1);
    expect(polarNight.at.keys, [Prayer.dhuhr]);
    // Every place and month gives an answer without failing.
    for (var lat = -90.0; lat <= 90; lat += 7.5) {
      for (var month = 1; month <= 12; month++) {
        for (final m in methods) {
          day(DateTime(2026, month, 15), lat, 0, m.id);
        }
      }
    }
  });

  test('times fall on the asked date on both sides of the date line', () {
    for (final (lng, offset) in [(-171.8, 13), (179.0, 12), (-157.9, -10), (106.8, 7)]) {
      final noon = day(
        DateTime(2026, 3, 5),
        -13.8,
        lng,
        'mwl',
        offset: offset,
      ).at[Prayer.dhuhr]!.add(Duration(hours: offset));
      expect([noon.day, noon.hour ~/ 3], [5, 4], reason: '$lng');
    }
  });

  test('adjustments, later Asr and Ramadan Isha', () {
    final d = DateTime(2026, 2, 20);
    final plain = day(d, -6.2, 106.8, 'kemenag', offset: 7).at;
    final moved = day(d, -6.2, 106.8, 'kemenag', offset: 7, adjust: {Prayer.fajr: 3, Prayer.isha: -4}).at;
    int minutes(Prayer p) => moved[p]!.difference(plain[p]!).inMinutes;
    expect([for (final p in Prayer.values) minutes(p)], [3, 3, 0, 0, 0, 0, -4]);
    expect(day(d, -6.2, 106.8, 'kemenag', shadow: 2, offset: 7).at[Prayer.asr]!.isAfter(plain[Prayer.asr]!), isTrue);
    final makkah = day(d, 21.4, 39.8, 'makkah', offset: 3, ramadan: true).at;
    expect(makkah[Prayer.isha]!.difference(makkah[Prayer.maghrib]!).inMinutes, 120);
  });

  test('the next prayer rolls over to tomorrow and counts an Isha after midnight', () {
    final days = [for (var i = 5; i < 8; i++) day(DateTime(2026, 1, i), -6.2, 106.8, 'kemenag', offset: 7)];
    final isha = days[1].at[Prayer.isha]!;
    expect(nextPrayer(isha.subtract(const Duration(minutes: 1)), days)!.prayer, Prayer.isha);
    final next = nextPrayer(isha, days)!;
    expect(next.prayer, Prayer.fajr);
    expect(next.at, days[2].at[Prayer.fajr]);
    // Sunrise is not a prayer.
    expect(nextPrayer(days[1].at[Prayer.fajr]!, days)!.prayer, Prayer.dhuhr);
  });

  test('the prayer whose time it is, and when it ends', () {
    final days = [for (var i = 5; i < 8; i++) day(DateTime(2026, 1, i), -6.2, 106.8, 'kemenag', offset: 7)];
    final at = days[1].at;
    const minute = Duration(minutes: 1);
    ({Prayer prayer, DateTime? until})? on(DateTime t) => currentPrayer(t, days);
    expect(on(at[Prayer.dhuhr]!), (prayer: Prayer.dhuhr, until: at[Prayer.asr]));
    expect(on(at[Prayer.asr]!.subtract(minute))!.prayer, Prayer.dhuhr);
    expect(on(at[Prayer.asr]!), (prayer: Prayer.asr, until: at[Prayer.maghrib]));
    expect(on(at[Prayer.maghrib]!), (prayer: Prayer.maghrib, until: at[Prayer.isha]));
    // Isha lasts past midnight, until Fajr; Fajr ends at sunrise, and then it is no prayer's time until Dhuhr.
    expect(on(at[Prayer.isha]!), (prayer: Prayer.isha, until: days[2].at[Prayer.fajr]));
    expect(on(at[Prayer.fajr]!.subtract(minute)), (prayer: Prayer.isha, until: at[Prayer.fajr]));
    expect(on(at[Prayer.fajr]!), (prayer: Prayer.fajr, until: at[Prayer.sunrise]));
    expect(on(at[Prayer.sunrise]!), isNull);
    expect(on(at[Prayer.dhuhr]!.subtract(minute)), isNull);
  });

  test('settings: kept on disk, damaged files start fresh, a move drops the old name', () {
    final dir = Directory.systemTemp.createTempSync('prayer');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/prayer.json').writeAsStringSync('{broken');
    final s = PrayerSettings.open(dir);
    expect(s.position, isNull);
    expect(s.setPosition(-6.17512, 106.82719), isTrue);
    final at = s.position!;
    expect(at, (lat: -6.175, lng: 106.827));
    s.setPlace(at, ['Gambir', 'Jakarta'], 'ID', 'en');
    expect(s.method.id, 'kemenag');
    s.setMethod('isna');
    s.setAdjust(Prayer.asr, 1);
    s.setAdjust(Prayer.fajr, -2);
    s.setAdjust(Prayer.asr, 0);
    s.setAdjust(Prayer.isha, 99);
    final again = PrayerSettings.open(dir);
    expect(again.method.id, 'isna');
    expect(again.adjust, {Prayer.fajr: -2, Prayer.isha: 60});
    expect(again.place, ['Gambir', 'Jakarta']);
    // A name looked up for the old place must not land on the new one.
    again.setPosition(-7.8, 110.37);
    expect(again.place, isEmpty);
    again.setPlace(at, ['Gambir'], 'ID', 'en');
    expect(again.place, isEmpty);
  });

  test('alerts: off at first, then more than a month ahead, in order, with adjustments and a last reminder', () {
    final dir = Directory.systemTemp.createTempSync('prayer');
    addTearDown(() => dir.deleteSync(recursive: true));
    final s = PrayerSettings.open(dir);
    final now = DateTime(2026, 12, 23, 9);
    s.setPosition(-6.1751, 106.8272);
    expect(alertList(s, now), isEmpty);
    s.setAlerts(PrayerSettings.canAlert.toSet());
    final all = alertList(s, now);
    expect(all.length, greaterThanOrEqualTo(alertDays * 5));
    expect(all.every((a) => a.at.isAfter(now)), isTrue);
    for (var i = 1; i < all.length; i++) {
      expect(all[i].at.isAfter(all[i - 1].at), isTrue);
    }
    expect(all.last.at.difference(now).inDays, greaterThanOrEqualTo(31));
    expect(all.last.text, words.alertsEnd);

    // Only the chosen prayers, moved by the reader's own minutes.
    s.setAlerts({Prayer.asr});
    final asr = alertList(s, now).first.at;
    s.setAdjust(Prayer.asr, 4);
    expect(alertList(s, now).first.at.difference(asr).inMinutes, 4);
    expect(PrayerSettings.open(dir).alerts, {Prayer.asr});
    s.setAlerts({});
    expect(alertList(s, now), isEmpty);
  });
}
