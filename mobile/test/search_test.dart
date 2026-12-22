import 'package:flutter_test/flutter_test.dart';
import 'package:sajadah/content/core.dart';
import 'package:sajadah/content/search.dart';
import 'package:sajadah/content/translation.dart';

import 'content_test.dart' show builtFile;

// Result counts from the website's search on the same content (22 December 2026), so the two stay alike.
const website = {
  'id': {'sabar': 91, 'kitab suci': 5, 'surga': 175, 'الرحمن': 48, 'صبر': 84, 'الحمد لله': 27},
  'en': {'patience': 18, 'the merciful': 164, 'paradise': 82},
};

void main() {
  test('search finds the same ayat as the website', () async {
    final core = await Core.open(builtFile('core'));
    for (final MapEntry(key: lang, value: queries) in website.entries) {
      final t = await Translation.open(builtFile('translation-${standardTranslation(lang)}'));
      final index = SearchIndex(core, t.ayat, lang);
      for (final MapEntry(key: q, value: n) in queries.entries) {
        expect(index.search(q).length, n, reason: '$lang "$q"');
      }
    }
  });

  test('the exact phrase ranks first', () async {
    final core = await Core.open(builtFile('core'));
    final t = await Translation.open(builtFile('translation-english_saheeh'));
    final hits = SearchIndex(core, t.ayat, 'en').search('the merciful');
    expect(hits.first.rank, 0);
  });
}
