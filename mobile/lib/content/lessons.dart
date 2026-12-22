import 'dart:convert';
import 'dart:io';

/// A text in Indonesian and English.
class Both {
  Both(this.id, this.en);
  factory Both.of(Object? j) {
    final m = (j as Map?)?.cast<String, dynamic>() ?? const {};
    return Both(m['id'] as String? ?? '', m['en'] as String? ?? '');
  }
  final String id, en;
  String pick(String language) => language == 'id' && id.isNotEmpty ? id : en;
}

/// A source a lesson explanation was adapted from.
class LessonCredit {
  LessonCredit(this.name, this.version, this.url, this.licence);
  final String name, version, url, licence;
}

/// One drill item: letters with fathah, and how they are read.
class Spoken {
  Spoken(this.text, this.apart, this.say, this.name);
  final String text, apart; // letters, never Quran text
  final Both say;
  final Both? name;
}

/// A block of reading practice: "new", "read" or "apart".
class Drill {
  Drill(this.kind, this.items);
  final String kind;
  final List<Spoken> items;
}

class Lesson {
  Lesson(this.slug, this.title, this.rules, this.paragraphs, this.translated, this.credits, this.drills, this.signs);
  final String slug;
  final Both title;
  final List<String> rules; // tajweed rule names, as in the core pack
  final List<Both> paragraphs;
  final String translated; // "", "id" or "en": the language translated from the other
  final List<LessonCredit> credits;
  final List<Drill> drills;
  final bool signs; // shows the waqf signs
}

class Level {
  Level(this.slug, this.title, this.about, this.lessons);
  final String slug;
  final Both title, about;
  final List<Lesson> lessons;
}

/// The lessons pack: shared content, the same file as the website reads.
class Lessons {
  Lessons(this.levels);
  final List<Level> levels;

  static Future<Lessons> open(String path) async => parse(utf8.decode(gzip.decode(await File(path).readAsBytes())));

  static Lessons parse(String json) {
    Lesson lesson(Map<String, dynamic> l) {
      final blocks = (l['explain'] as List? ?? const []).cast<Map<String, dynamic>>();
      return Lesson(
        l['slug'] as String,
        Both.of(l['title']),
        (l['rules'] as List? ?? const []).cast<String>(),
        [for (final b in blocks) Both(b['id'] as String? ?? '', b['en'] as String? ?? '')],
        blocks.map((b) => b['translated'] as String? ?? '').firstWhere((t) => t.isNotEmpty, orElse: () => ''),
        [
          for (final b in blocks)
            for (final c in (b['credits'] as List? ?? const []).cast<Map<String, dynamic>>())
              LessonCredit(
                c['name'] as String? ?? '',
                c['version'] as String? ?? '',
                c['url'] as String? ?? '',
                c['licence'] as String? ?? '',
              ),
        ],
        [
          for (final d in (l['drills'] as List? ?? const []).cast<Map<String, dynamic>>())
            Drill(d['kind'] as String, [
              for (final row in (d['lines'] as List? ?? const []))
                for (final s in (row as List).cast<Map<String, dynamic>>())
                  Spoken(
                    s['text'] as String,
                    s['apart'] as String? ?? '',
                    Both.of(s['say']),
                    s['name'] == null ? null : Both.of(s['name']),
                  ),
            ]),
        ],
        l['signs'] as bool? ?? false,
      );
    }

    return Lessons([
      for (final v in (jsonDecode(json) as List).cast<Map<String, dynamic>>())
        Level(v['slug'] as String, Both.of(v['title']), Both.of(v['about']), [
          for (final l in (v['lessons'] as List).cast<Map<String, dynamic>>()) lesson(l),
        ]),
    ]);
  }
}
