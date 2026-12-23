import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sajadah/content/core.dart';
import 'package:sajadah/content/translation.dart';
import 'package:sajadah/ui/guide.dart';
import 'package:sajadah/ui/palette.dart';
import 'package:sajadah/words.dart';

import 'content_test.dart' show builtFile;

void main() {
  late Core core;
  late Translation translation;
  setUpAll(() async {
    core = await Core.open(builtFile('core'));
    translation = await Translation.open(builtFile('translation-indonesian_affairs'));
  });

  test('saktah is only where the small sin stands by itself, not on a letter', () {
    final (n, at) = signPlaces(core, 0x06DC);
    expect(n, 5);
    expect([for (final i in at) core.keyAt(i)], ['18:1', '36:52', '69:28', '75:27', '83:14']);
    // The counts the website shows.
    expect([for (final s in waqfSigns) signPlaces(core, s).$1], [22, 603, 1972, 12, 1682, 68, 5]);
  });

  test('every colour can be read on the card', () {
    for (final b in Brightness.values) {
      final paper = Palette.of(b).paper.computeLuminance();
      for (final a in ['stop', 'rather-stop', 'either', 'rather-go', 'go', 'pause', 'same']) {
        final c = adviceColour(a, b).computeLuminance();
        final ratio = c > paper ? (c + .05) / (paper + .05) : (paper + .05) / (c + .05);
        expect(ratio, greaterThan(4.5), reason: '$a $b');
      }
    }
  });

  for (final (size, scale, brightness, language) in [
    (const Size(384, 832), 1.0, Brightness.light, 'id'),
    (const Size(320, 640), 1.6, Brightness.dark, 'en'),
    (const Size(832, 384), 1.0, Brightness.light, 'id'),
  ]) {
    testWidgets('the waqf screen fits and opens an ayah list: $size $scale', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(() => languageChoice.value = null);
      languageChoice.value = language;
      String? opened;
      await tester.pumpWidget(
        MaterialApp(
          theme: Palette.of(brightness).theme(),
          home: WaqfPage(core: core, translation: translation, open: (k) => opened = k),
        ),
      );
      final last = find.textContaining(language == 'id' ? 'perlu dihindari' : 'Avoid it');
      await tester.scrollUntilVisible(last, 300, scrollable: find.byType(Scrollable).first);
      expect(last, findsOneWidget);
      await tester.scrollUntilVisible(find.text('Saktah'), -200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Saktah'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saktah'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ListTile).first);
      expect(opened, '18:1');
    });
  }
}
