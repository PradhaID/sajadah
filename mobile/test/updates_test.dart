import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sajadah/ui/updates.dart';
import 'package:sajadah/words.dart';

void main() {
  const channel = MethodChannel('sajadah/updates');
  final asked = <String>[];

  /// Google Play answers each question with [answers], or an error for a missing one.
  void play(Map<String, String> answers) {
    asked.clear();
    appUpdates.value = UpdateStep.unknown;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      return answers[call.method] ?? (throw PlatformException(code: 'failed'));
    });
  }

  Future<void> show(WidgetTester tester) async {
    languageChoice.value = 'en';
    addTearDown(() => languageChoice.value = null);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Column(children: [UpdateCard()])),
      ),
    );
  }

  testWidgets('a newer version: update, download, install', (tester) async {
    play({'check': 'available', 'start': 'downloading', 'install': 'unknown'});
    await show(tester);
    expect(find.byType(UpdateTile), findsNothing);
    await appUpdates.look();
    await tester.pump();
    await tester.tap(find.text(words.updateNow));
    await tester.pumpAndSettle();
    expect(find.text(words.updateDownloading), findsOneWidget);
    // Android says when the download is done.
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('step', 'ready')),
      (_) {},
    );
    await tester.pump();
    expect(asked, ['check', 'start']); // nothing is installed before the reader says so
    await tester.tap(find.text(words.updateInstall));
    await tester.pump();
    expect(asked.last, 'install');
  });

  testWidgets('nothing is shown offline, without a newer version, or outside Google Play', (tester) async {
    await show(tester);
    for (final answer in [
      <String, String>{},
      {'check': 'none'},
      {'check': 'elsewhere'},
    ]) {
      play(answer);
      await appUpdates.look();
      await tester.pump();
      expect(find.byType(UpdateTile), findsNothing);
    }
  });

  test('a lost connection keeps what is known; the reader who asks is told', () async {
    play({'check': 'available'});
    await appUpdates.look();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'failed'),
    );
    await appUpdates.look();
    expect(appUpdates.value, UpdateStep.available);
    await appUpdates.check();
    expect(appUpdates.value, UpdateStep.failed);
  });
}
