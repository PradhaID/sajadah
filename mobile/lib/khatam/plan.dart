import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

/// "2027-02-08", for a day as the phone's calendar has it.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Whole calendar days from [a] to [b], also across a change to summer time, when a day has 23 or 25 hours.
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// A plan to finish the mushaf by a day, kept in the user folder (khatam.json). Content updates never touch it.
/// Only [mark] moves it: opening a page does not mean it was read.
class Khatam {
  Khatam(this.file, this.values);
  final File file;
  final Map<String, dynamic> values;

  static Khatam open(Directory user) {
    final f = File('${user.path}/khatam.json');
    try {
      return Khatam(f, jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
    } on Object {
      return Khatam(f, {});
    }
  }

  /// Changes with every save, so that Home and the reader follow the plan.
  static final changes = ValueNotifier(0);

  void _save() {
    file.parent.createSync(recursive: true);
    final tmp = File('${file.path}.tmp')..writeAsStringSync(jsonEncode(values), flush: true);
    tmp.renameSync(file.path);
    changes.value++;
  }

  /// The last day of the plan, or null without a plan.
  DateTime? get end => switch (values['end']) {
    final String s => DateTime.tryParse(s),
    _ => null,
  };
  bool get active => end != null;

  /// The page the plan began at.
  int get from => switch (values['from']) {
    final int n when n > 0 => n,
    _ => 1,
  };

  /// The furthest page read on each day that had one, by [dayKey].
  Map<String, int> get _marks => {
    if (values['marks'] case final Map m)
      for (final e in m.entries)
        if (e.value case final int n) '${e.key}': n,
  };

  int _last(Iterable<String> days) =>
      days.isEmpty ? from - 1 : _marks[days.reduce((a, b) => a.compareTo(b) > 0 ? a : b)]!;

  /// The last page read; the page before [from] when nothing is read yet.
  int get read => _last(_marks.keys);

  /// What was read before [now]'s day. Today's goal is counted from here, so it stays the same while reading.
  int _before(DateTime now) => min(read, _last(_marks.keys.where((d) => d.compareTo(dayKey(now)) < 0)));

  /// The days left, with today. Never less than one, so that a plan past its day asks for all that is left.
  int daysLeft(DateTime now) => max(1, daysBetween(now, end!) + 1);
  bool late(DateTime now) => daysBetween(now, end!) < 0;

  /// The page to reach today in a mushaf of [pages]. Days without reading spread over the days that are left.
  int goal(DateTime now, int pages) {
    final b = _before(now);
    return min(pages, b + ((pages - b) / daysLeft(now)).ceil());
  }

  /// All the pages of today, read or not.
  int today(DateTime now, int pages) => goal(now, pages) - _before(now);
  int leftToday(DateTime now, int pages) => max(0, goal(now, pages) - read);
  bool finished(int pages) => active && read >= pages;

  /// Begins a new plan from page [from], with [days] days counting today. The reminder stays as it was.
  void start(DateTime now, {required int from, required int days}) {
    values
      ..['from'] = from
      ..['marks'] = <String, int>{};
    setDays(now, days);
  }

  void setDays(DateTime now, int days) {
    values['end'] = dayKey(DateTime(now.year, now.month, now.day + days - 1));
    _save();
  }

  /// Read up to [page], today. An earlier page than before corrects a wrong tap.
  void mark(DateTime now, int page) {
    final today = dayKey(now);
    values['marks'] = {
      for (final e in _marks.entries)
        if (e.key.compareTo(today) < 0) e.key: e.value, // later days are from a clock that was ahead
      today: max(from - 1, page),
    };
    _save();
  }

  /// Ends the plan; the time of the reminder is kept for the next one.
  void stop() {
    values.removeWhere((k, _) => k != 'remindAt');
    _save();
  }

  /// Whether a daily reminder is on, and its time in minutes after midnight.
  bool get reminds => active && values['remind'] == true;
  int get remindAt => switch (values['remindAt']) {
    final int n when n >= 0 && n < 1440 => n,
    _ => 19 * 60 + 30,
  };

  void setReminder({bool? on, int? at}) {
    if (on != null) values['remind'] = on;
    if (at != null) values['remindAt'] = at % 1440;
    _save();
  }

  /// The coming reminders, for [days] days at most and not after the plan. Not today when today's pages are read.
  List<DateTime> reminders(DateTime now, int pages, {int days = 60}) {
    if (!reminds || finished(pages)) return const [];
    final last = late(now) ? 0 : daysBetween(now, end!);
    return [
      for (var i = leftToday(now, pages) == 0 ? 1 : 0; i <= min(days, last); i++)
        if (DateTime(now.year, now.month, now.day + i, remindAt ~/ 60, remindAt % 60) case final at
            when at.isAfter(now))
          at,
    ];
  }
}
