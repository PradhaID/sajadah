import 'dart:async';

import 'package:flutter/services.dart';

import '../ui/calendar.dart';
import '../words.dart';
import 'settings.dart';

const alertChannel = MethodChannel('sajadah/alerts');

/// The days saved on the phone each time. More than a month, so a phone that stays offline, or an app that is not
/// opened, still has a full month ahead.
const alertDays = 60;

/// The notifications from [now] on: a time, a title and a text. The last one asks to open the app, which saves the
/// next days.
List<({DateTime at, String title, String text})> alertList(
  PrayerSettings s,
  DateTime now, {
  bool Function(DateTime day)? ramadan,
}) {
  final chosen = s.alerts, t = words;
  if (chosen.isEmpty || s.position == null) return const [];
  // Yesterday too, as Isha can be after midnight.
  final out = [
    for (var i = -1; i <= alertDays; i++)
      ...() {
        final day = DateTime(now.year, now.month, now.day + i);
        final times = s.times(day, ramadan: ramadan?.call(day) ?? false);
        return [
          for (final p in chosen)
            if (times.at[p] case final at? when at.isAfter(now))
              (at: at, title: t.prayers[p.index], text: t.alertText(t.prayers[p.index])),
        ];
      }(),
  ]..sort((a, b) => a.at.compareTo(b.at));
  if (out.isNotEmpty) {
    out.add((at: out.last.at.add(const Duration(minutes: 30)), title: t.prayerTimes, text: t.alertsEnd));
  }
  return out;
}

/// Whether the app was opened by tapping a notification. True once for each tap.
Future<bool> alertTapped() async {
  try {
    return await alertChannel.invokeMethod<bool>('tapped') ?? false;
  } on Object {
    return false; // no such channel (iOS, tests)
  }
}

var _turn = 0;

/// Saves the coming notifications on the phone, in place of the earlier ones. Needs no internet.
Future<void> saveAlerts(PrayerSettings s) async {
  final turn = ++_turn;
  try {
    final now = DateTime.now(), fasting = <DateTime>{};
    if (s.alerts.isNotEmpty && s.method.ishaMinutes != null) {
      for (var i = 0; i < 4; i++) {
        final m = DateTime(now.year, now.month + i);
        final h = await hijriMonth(m.year, m.month, 'en');
        for (var d = 0; d < (h?.months.length ?? 0); d++) {
          if (h!.months[d] == 9) fasting.add(DateTime(m.year, m.month, d + 1));
        }
      }
    }
    if (turn != _turn) return; // a later change is already being saved
    final list = alertList(s, now, ramadan: fasting.contains);
    await alertChannel.invokeMethod<void>('save', {
      'channel': words.prayerTimes,
      'at': [for (final a in list) a.at.millisecondsSinceEpoch],
      'title': [for (final a in list) a.title],
      'text': [for (final a in list) a.text],
    });
  } on Object {
    // No such channel (iOS, tests): there are no notifications.
  }
}
