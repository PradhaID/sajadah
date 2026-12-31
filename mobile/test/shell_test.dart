import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sajadah/content/core.dart';
import 'package:sajadah/content/pages.dart';
import 'package:sajadah/content/translation.dart';
import 'package:sajadah/khatam/plan.dart';
import 'package:sajadah/main.dart';
import 'package:sajadah/ui/palette.dart';
import 'package:sajadah/words.dart';

import 'content_test.dart' show builtFile;

void main() {
  late Core core;
  late PageFile pages;
  late Translation translation;
  setUpAll(() async {
    core = await Core.open(builtFile('core'));
    pages = await PageFile.open(builtFile('pages-bold'));
    translation = await Translation.open(builtFile('translation-indonesian_affairs'));
  });

  for (final (name, size, scale, brightness, language) in [
    ('phone', const Size(384, 832), 1.0, Brightness.light, 'en'),
    ('small phone, large text', const Size(320, 640), 1.6, Brightness.dark, 'id'),
    ('landscape', const Size(832, 384), 1.0, Brightness.light, 'id'),
  ]) {
    testWidgets('home, tabs, juz and back: $name', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(() => languageChoice.value = null);
      languageChoice.value = language;
      final dir = Directory.systemTemp.createTempSync('shell');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/prayer.json')
          .writeAsStringSync('{"lat":-6.175,"lng":106.827,"place":["Gambir","Kota Jakarta Pusat"],"country":"ID"}');
      final settings = Settings.open(dir)..set('page', 50);
      await tester.pumpWidget(
        MaterialApp(
          theme: Palette.of(brightness).theme(),
          home: Shell(
            core: core,
            pages: pages,
            translation: translation,
            settings: settings,
            notes: Notes.open(dir),
            bookmarks: Bookmarks.open(dir),
            onSettings: (_, _) async => true,
            lessons: ValueNotifier(null),
            user: dir,
          ),
        ),
      );
      final t = words;
      int tab() => tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;
      Future<void> settle() => tester.pump(const Duration(milliseconds: 600)).then((_) => tester.pump());

      expect(tab(), 0);
      expect(find.text(t.nextPrayer), findsOneWidget);

      // Prayer Times over Home, and back.
      await tester.tap(find.text(t.nextPrayer));
      await settle();
      await settle();
      expect(find.text('Gambir'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle();
      await settle();
      expect(tab(), 0);

      // A juz opens in the reader, at its page.
      await tester.scrollUntilVisible(find.text(t.byJuz), 80, scrollable: find.byType(Scrollable).last);
      await tester.ensureVisible(find.text(t.byJuz));
      await tester.pump();
      await tester.tap(find.text(t.byJuz));
      await settle();
      await settle();
      await tester.tap(find.text(t.juz(2)));
      await settle();
      await settle();
      expect(find.byType(NavigationBar), findsNothing); // reading has the whole height
      expect(settings.page, core.pageOf(core.juz[1]));
      final pageHeight = tester.getSize(find.byType(PageView)).height;

      await tester.binding.handlePopRoute();
      await settle();
      expect(tab(), 0);

      // A khatam plan: made from Home, moved only by the button under a page, and undone.
      Future<void> tapText(String text) async {
        await tester.ensureVisible(find.text(text).last);
        await tester.pump();
        await tester.tap(find.text(text).last);
        await settle();
        await settle();
      }

      final plan = Khatam.open(dir);
      expect(plan.active, isFalse);
      await tester.scrollUntilVisible(find.text(t.khatam), -80, scrollable: find.byType(Scrollable).last);
      await tapText(t.khatam);
      expect(find.text(t.perDay(21)), findsOneWidget);
      await tapText(t.startPlan);
      expect(find.text(t.pagesLeft(21)), findsOneWidget);
      expect(find.text(t.remind), findsNothing); // no notifications here
      await tapText(t.readFrom(1));
      // The button takes no height from the page. The test font is too wide for one row on a phone.
      if (size.width > 600) expect(tester.getSize(find.byType(PageView)).height, pageHeight);
      expect(settings.page, 1);
      expect(Khatam.open(dir).read, 0);
      await tapText(t.readToHere);
      expect(Khatam.open(dir).read, 1);
      expect(find.text(t.alreadyRead), findsOneWidget);
      expect(find.text(t.pagesLeft(20)), findsOneWidget);
      await tapText(t.undo);
      expect(Khatam.open(dir).read, 0);
      await tapText(t.readToHere);
      await tester.binding.handlePopRoute();
      await settle();
      expect(tab(), 0);
      await tester.pump(const Duration(seconds: 7)); // the message has gone
      await settle();
      await tester.scrollUntilVisible(find.text(t.readTo(21)), 80, scrollable: find.byType(Scrollable).last);
      await tapText(t.khatam);
      await tapText(t.endPlan);
      await tapText(t.endPlan);
      expect(find.text(t.startPlan), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle();
      await settle();

      // The other places, then Back goes home.
      for (final icon in [Icons.explore_outlined, Icons.calendar_month_outlined]) {
        await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(icon)));
        await settle();
      }
      expect(tab(), 3);
      await tester.binding.handlePopRoute();
      await settle();
      expect(tab(), 0);
      await tester.pumpWidget(const SizedBox()); // stops the clocks
    });
  }
}
