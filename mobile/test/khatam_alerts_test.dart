import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sajadah/khatam/plan.dart';
import 'package:sajadah/prayer/alerts.dart';
import 'package:sajadah/prayer/settings.dart';
import 'package:sajadah/prayer/times.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('prayers and khatam reminders are saved together, in order, and each works alone', () async {
    final dir = Directory.systemTemp.createTempSync('alerts');
    addTearDown(() => dir.deleteSync(recursive: true));
    Map<Object?, Object?> saved = {};
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(alertChannel, (call) async {
      if (call.method == 'save') saved = call.arguments as Map<Object?, Object?>;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(alertChannel, null));
    Future<List<String>> kinds() async {
      await saveAlerts(PrayerSettings.open(dir));
      final at = (saved['at']! as List).cast<int>();
      expect(at, [...at]..sort());
      for (final k in ['title', 'text', 'kind']) {
        expect(saved[k], hasLength(at.length));
      }
      return (saved['kind']! as List).cast<String>();
    }

    expect(await kinds(), isEmpty);
    final k = Khatam.open(dir)
      ..start(DateTime.now(), from: 1, days: 30)
      ..setReminder(on: true, at: 12 * 60);
    final alone = await kinds(); // no place is known
    expect(alone.toSet(), {'khatam'});
    expect(alone.length, inInclusiveRange(29, 30));
    PrayerSettings.open(dir)
      ..setPosition(-6.175, 106.827)
      ..setAlerts({Prayer.fajr});
    final both = await kinds();
    expect(both.where((e) => e == 'khatam'), hasLength(alone.length));
    expect(both.where((e) => e == 'prayer').length, greaterThan(alertDays));
    k.stop();
    expect((await kinds()).toSet(), {'prayer'});
  });
}
