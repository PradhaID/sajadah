import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../words.dart';
import 'times.dart';

/// The place and choices for prayer times, kept in the user folder (prayer.json). Content updates never touch it.
class PrayerSettings {
  PrayerSettings(this.file, this.values);
  final File file;
  final Map<String, dynamic> values;

  PrayerSettings.empty() : this(File(''), {});

  static PrayerSettings open(Directory user) {
    final f = File('${user.path}/prayer.json');
    try {
      return PrayerSettings(f, jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
    } on Object {
      return PrayerSettings(f, {});
    }
  }

  /// Changes with every save, so that a screen behind the one in use shows the new times.
  static final changes = ValueNotifier(0);

  void _save() {
    file.parent.createSync(recursive: true);
    final tmp = File('${file.path}.tmp')..writeAsStringSync(jsonEncode(values), flush: true);
    tmp.renameSync(file.path);
    changes.value++;
  }

  /// Where the reader was last found, or null before the first time.
  ({double lat, double lng})? get position {
    final lat = values['lat'], lng = values['lng'];
    if (lat is! num || lng is! num || lat.abs() > 90 || lng.abs() > 180) return null;
    return (lat: lat.toDouble(), lng: lng.toDouble());
  }

  List<String> get place => switch (values['place']) {
    final List l => l.whereType<String>().toList(),
    _ => const [],
  };
  String? get placeLanguage => values['placeLanguage'] as String?;

  /// The chosen method, or the usual one of the country (before it is known: of the language).
  Method get method => methodOf(
    values['method'] as String? ??
        standardMethod(values['country'] as String? ?? (appLanguage() == 'id' ? 'ID' : null)),
  );
  int get asrShadow => values['asr'] == 2 ? 2 : 1;
  Map<Prayer, int> get adjust {
    final a = values['adjust'];
    return {
      if (a is Map)
        for (final p in Prayer.values)
          if (a[p.name] case final int n when n != 0) p: n.clamp(-most, most),
    };
  }

  static const most = 60;

  /// The prayers that can have a notification, and those that have one. None until the reader turns them on.
  static const canAlert = [Prayer.fajr, Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha];
  Set<Prayer> get alerts {
    final a = values['alerts'];
    return {
      if (a is List)
        for (final p in canAlert)
          if (a.contains(p.name)) p,
    };
  }

  void setAlerts(Set<Prayer> prayers) {
    values['alerts'] = [for (final p in prayers) p.name];
    _save();
  }

  void setMethod(String id) {
    values['method'] = id;
    _save();
  }

  void setAsr(int shadow) {
    values['asr'] = shadow;
    _save();
  }

  void setAdjust(Prayer p, int minutes) {
    values['adjust'] = {
      for (final e in {...adjust, p: minutes.clamp(-most, most)}.entries)
        if (e.value != 0) e.key.name: e.value,
    };
    _save();
  }

  void clearAdjust() {
    values.remove('adjust');
    _save();
  }

  /// Keeps a new position, to about 100 metres, which is enough for the times and the village. A name that belongs to
  /// another place is dropped. True when the place needs a name.
  bool setPosition(double lat, double lng) {
    double cut(double d) => (d * 1000).round() / 1000;
    final old = position;
    final moved = old == null || (old.lat - lat).abs() > 0.005 || (old.lng - lng).abs() > 0.005;
    if (moved) {
      values
        ..remove('place')
        ..remove('placeLanguage');
      values['lat'] = cut(lat);
      values['lng'] = cut(lng);
      _save();
    }
    return place.isEmpty || placeLanguage != appLanguage();
  }

  /// Keeps the name found for [at], unless the position changed while it was looked up.
  void setPlace(({double lat, double lng}) at, List<String> names, String? country, String language) {
    if (at != position) return;
    values['place'] = names;
    values['placeLanguage'] = language;
    if (country != null) values['country'] = country;
    _save();
  }

  DayTimes times(DateTime day, {bool ramadan = false}) => prayerTimes(
    day,
    position!.lat,
    position!.lng,
    method,
    offset: DateTime(day.year, day.month, day.day, 12).timeZoneOffset,
    asrShadow: asrShadow,
    ramadan: ramadan,
    adjust: adjust,
  );
}
