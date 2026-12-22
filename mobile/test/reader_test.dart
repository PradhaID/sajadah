import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:sajadah/content/core.dart';
import 'package:sajadah/content/pages.dart';
import 'package:sajadah/content/translation.dart';
import 'package:sajadah/main.dart';
import 'package:sajadah/ui/page_painter.dart';

import 'content_test.dart' show builtFile;

void main() {
  test('every word on the required pages has a box inside the page, with its ayah', () async {
    final core = await Core.open(builtFile('core'));
    final pages = await PageFile.open(builtFile('pages-bold'));
    final paths = GlyphPaths(pages);
    for (final n in [1, 2, 19, 50, 187, 226, 236, 293, 440, 604]) {
      final lines = pages.page(n), full = pageSize(pages, lines.length);
      final boxes = wordBoxes(lines, paths, (l, w) => core.lineAyat(core.lines[n - 1][l], w));
      final words = [
        for (var l = 0; l < lines.length; l++) ...core.lineAyat(core.lines[n - 1][l], lines[l].words.length),
      ];
      expect(boxes.map((b) => b.ayah).toList(), words, reason: 'page $n');
      for (final b in boxes) {
        expect(Offset.zero & full, predicate<Rect>((r) => r.overlaps(b.rect)), reason: 'page $n ${b.ayah}');
      }
    }
  });

  test('notes are saved in one step and an empty note is removed', () async {
    final dir = await Directory.systemTemp.createTemp('notes');
    final notes = Notes.open(dir)..set('2:255', 'ayat kursi');
    expect(Notes.open(dir).values, {'2:255': 'ayat kursi'});
    notes.set('2:255', '  ');
    expect(Notes.open(dir).values, isEmpty);
    expect(dir.listSync().map((f) => f.uri.pathSegments.last), ['notes.json']);
    await dir.delete(recursive: true);
  });

  test('both standard translations open whole, unchanged from the pack', () async {
    for (final lang in ['id', 'en']) {
      final t = await Translation.open(builtFile('translation-${standardTranslation(lang)}'));
      expect(t.language, lang);
      expect(t.ayat.length, 6236);
      expect(t.credit, contains(t.version));
    }
  });

  test('bookmarks toggle and keep their order across restarts', () async {
    final dir = await Directory.systemTemp.createTemp('bookmarks');
    Bookmarks.open(dir)
      ..toggle('2:255')
      ..toggle('1:1')
      ..toggle('36:1')
      ..toggle('1:1');
    expect(Bookmarks.open(dir).keys, ['2:255', '36:1']);
    await dir.delete(recursive: true);
  });
}
