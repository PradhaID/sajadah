import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sajadah/khatam/plan.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('khatam'));
  tearDown(() => dir.deleteSync(recursive: true));
  const pages = 604;
  final day1 = DateTime(2027, 2, 8, 9);
  DateTime day(int n) => DateTime(2027, 2, 7 + n, 9);
  Khatam plan({int from = 1, int days = 30}) => Khatam.open(dir)..start(day1, from: from, days: days);

  test('reading each day\'s pages finishes on the last day, never later', () {
    for (final days in [1, 2, 29, 30, 60, 365, 700]) {
      for (final from in [1, 50, 604]) {
        final k = plan(from: from, days: days);
        for (var d = 1; d <= days; d++) {
          if (k.finished(pages)) break;
          expect(k.leftToday(day(d), pages), greaterThan(0));
          k.mark(day(d), k.goal(day(d), pages));
          expect(k.leftToday(day(d), pages), 0);
        }
        expect(k.finished(pages), isTrue, reason: '$days days from $from');
      }
    }
  });

  test('thirty days: 21 pages on the first, and the goal stays while reading', () {
    final k = plan();
    expect((k.read, k.goal(day1, pages), k.today(day1, pages), k.daysLeft(day1)), (0, 21, 21, 30));
    k.mark(day1, 10);
    expect((k.goal(day1, pages), k.leftToday(day1, pages)), (21, 11));
    k.mark(day1, 40); // ahead
    expect((k.goal(day1, pages), k.leftToday(day1, pages)), (21, 0));
    expect(k.goal(day(2), pages), 40 + 20); // 564 over 29 days
  });

  test('missed days spread over the rest', () {
    final k = plan()..mark(day1, 21);
    expect(k.today(day(11), pages), ((604 - 21) / 20).ceil());
  });

  test('a wrong tap is corrected, also below what was read before today', () {
    final k = plan()
      ..mark(day1, 20)
      ..mark(day(2), 500);
    k.mark(day(2), 41);
    expect((k.read, k.goal(day(2), pages)), (41, 20 + (584 / 29).ceil()));
    k.mark(day(2), 10);
    expect(k.read, 10);
    expect(k.leftToday(day(2), pages), greaterThan(0));
    k.mark(day(2), -5);
    expect(k.read, 0);
  });

  test('past the last day, all that is left is for today', () {
    final k = plan(days: 2)..mark(day1, 100);
    expect((k.late(day(3)), k.daysLeft(day(3)), k.goal(day(3), pages)), (true, 1, 604));
    k.setDays(day(3), 10);
    expect((k.late(day(3)), k.daysLeft(day(3)), k.read), (false, 10, 100));
  });

  test('midnight and a clock set back', () {
    final k = plan()..mark(DateTime(2027, 2, 8, 23, 59), 21);
    expect(k.leftToday(DateTime(2027, 2, 9, 0, 1), pages), greaterThan(0));
    k.mark(day(5), 60);
    k.mark(day(3), 45);
    expect((k.read, k.leftToday(day(3), pages) >= 0), (45, true));
  });

  test('calendar days across summer time and the year', () {
    for (var d = 0; d < 400; d++) {
      expect(daysBetween(DateTime(2026, 12, 30, 23), DateTime(2026, 12, 30 + d, 1)), d);
    }
  });

  test('kept on disk; a damaged file starts fresh; stopping keeps only the time', () {
    plan()
      ..mark(day1, 21)
      ..setReminder(on: true, at: 5 * 60);
    final k = Khatam.open(dir);
    expect((k.read, k.reminds, k.remindAt, k.end), (21, true, 300, DateTime(2027, 3, 9)));
    k.stop();
    final again = Khatam.open(dir);
    expect((again.active, again.reminds, again.remindAt), (false, false, 300));
    for (final bad in ['{', '[]', '{"end":5,"marks":[],"from":"x","remindAt":-4}', '{"end":"soon"}']) {
      File('${dir.path}/khatam.json').writeAsStringSync(bad);
      expect(Khatam.open(dir).active, isFalse, reason: bad);
    }
  });

  test('reminders: off at first, until the last day, not when today is read', () {
    final k = plan(days: 5);
    expect(k.reminders(day1, pages), isEmpty);
    k.setReminder(on: true, at: 20 * 60);
    expect(k.reminders(day1, pages).map((d) => (d.day, d.hour)), [for (var d = 8; d <= 12; d++) (d, 20)]);
    expect(k.reminders(DateTime(2027, 2, 8, 21), pages).first.day, 9);
    k.mark(day1, k.goal(day1, pages));
    expect(k.reminders(day1, pages).first.day, 9);
    expect(k.reminders(day(9), pages), hasLength(1)); // late: only today
    k.setDays(day1, 365);
    expect(k.reminders(day1, pages), hasLength(60));
    k.mark(day1, pages);
    expect(k.reminders(day1, pages), isEmpty);
  });
}
