import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sajadah/content/lessons.dart';

void main() {
  test('the built lessons pack reads, with drills, explanations and credits', () async {
    final m = jsonDecode(File('../build/content/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final p = (m['packs'] as List).cast<Map<String, dynamic>>().firstWhere((p) => p['name'] == 'lessons');
    final l = await Lessons.open('../build/content/${p['file']}');
    expect(l.levels, hasLength(6));
    final first = l.levels.first.lessons.first;
    expect(first.drills.first.kind, 'new');
    expect(first.drills.first.items.first.name?.id, 'Alif');
    expect(first.drills.first.items[1].say.id, 'ba');
    final kasrah = l.levels[1].lessons.first;
    expect(kasrah.paragraphs, isNotEmpty);
    expect(kasrah.credits.first.licence, 'CC BY-SA 4.0');
    expect(l.levels[4].lessons.first.signs, isTrue);
    final apart = l.levels.first.lessons.firstWhere((x) => x.slug == 'combining-letters').drills.first;
    expect(apart.items.every((s) => s.apart.isNotEmpty), isTrue);
  });
}
