import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sajadah/content/core.dart';
import 'package:sajadah/content/translation.dart';
import 'package:sajadah/main.dart';
import 'package:sajadah/words.dart';

import 'content_test.dart' show builtFile;

void main() {
  late Core core;
  late Translation translation;
  setUpAll(() async {
    core = await Core.open(builtFile('core'));
    translation = await Translation.open(builtFile('translation-indonesian_affairs'));
  });

  test('an ayah is given exactly as stored, without the basmala before it', () {
    for (final s in core.surahs) {
      for (var a = 1; a <= s.ayat; a++) {
        final whole = core.ayat[core.indexOf(s.number, a)], text = core.ayahText(s.number, a);
        expect(whole.endsWith(text) && text.isNotEmpty && text.trim() == text, isTrue, reason: '${s.number}:$a');
        if (a > 1 || core.basmala[s.number - 1] == 0) expect(text, whole);
      }
    }
  });

  testWidgets('copy and share', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => languageChoice.value = null);
    languageChoice.value = 'id';
    String? clipboard, shared;
    var menu = true; // whether the phone has a share menu
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard = (call.arguments as Map)['text'] as String;
      return null;
    });
    messenger.setMockMethodCallHandler(const MethodChannel('sajadah/system'), (call) async {
      if (menu) shared = (call.arguments as Map)['text'] as String;
      return menu;
    });
    final dir = Directory.systemTemp.createTempSync('share');
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AyahSheet(
            ayah: '2:255',
            core: core,
            translation: translation,
            notes: Notes.open(dir),
            bookmarks: Bookmarks.open(dir),
          ),
        ),
      ),
    );
    final i = core.indexOf(2, 255);
    await tester.tap(find.byTooltip(words.copyAyah));
    await tester.pump();
    expect(clipboard, startsWith('${core.ayat[i]} (2:255)\n\n${translation.ayat[i]}\n\n'));
    expect(clipboard, contains('https://quran.pradha.id/id/2:255\n'));
    expect(clipboard, endsWith(translation.credit));
    expect(find.byTooltip(words.copied), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byTooltip(words.copied), findsNothing);

    final first = clipboard;
    clipboard = null;
    await tester.tap(find.byTooltip(words.shareAyah));
    await tester.pump();
    expect((shared, clipboard), (first, null));
    menu = false; // then it is copied instead
    await tester.tap(find.byTooltip(words.shareAyah));
    await tester.pump();
    expect(clipboard, first);
    await tester.pump(const Duration(seconds: 3));
  });
}
