import 'dart:convert';
import 'dart:io';

/// One surah, as in the core pack.
class Surah {
  Surah(this.number, this.ayat, this.start, this.arabic, this.latin, this.english, this.indonesian);
  final int number, ayat, start;
  final String arabic, latin, english;
  final String indonesian; // meaning of the name, from Indonesian Wikipedia (CC BY-SA 4.0)

  /// The meaning of the name in [language].
  String meaning(String language) => language == 'id' && indonesian.isNotEmpty ? indonesian : english;
}

/// A source whose licence asks to be credited, as listed in the core pack.
class Credit {
  Credit(this.name, this.version, this.url, this.licence);
  final String name, version, url, licence;
}

/// The printed line of a page: a heading, a basmala, or text starting at [surah]:[ayah], word [word].
class PrintedLine {
  PrintedLine(this.kind, this.surah, this.ayah, this.word);
  final String kind; // 'S', 'B' or 'T'
  final int surah, ayah, word;
}

/// The parts of the core pack the reader uses. Ayah text is kept exactly as stored, never changed.
class Core {
  Core._(
    this.surahs,
    this.ayat,
    this.basmala,
    this.pages,
    this.juz,
    this.lines,
    this._words,
    this.credits,
    this.rules,
    this.ruleAyat,
  );

  /// Tajweed rule names, in the order the annotations number them.
  final List<String> rules;

  /// For each rule, the ayat (by index) its annotation data marks. Read from the data, never decided here.
  final List<List<int>> ruleAyat;

  /// Every source the core pack credits, with its version and licence.
  final List<Credit> credits;

  /// Reads the plain (unpacked) core pack.
  factory Core.parse(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    final surahs = [
      for (final s in j['surahs'] as List)
        Surah(
          s['n'] as int,
          s['ayat'] as int,
          s['start'] as int,
          s['arabic'] as String,
          s['latin'] as String,
          s['english'] as String,
          s['indonesian'] as String? ?? '',
        ),
    ];
    final ayat = (j['ayat'] as List).cast<String>();
    final basmala = (j['basmala'] as List).cast<int>();
    final lines = [
      for (final page in j['lines'] as List)
        [
          for (final l in page as List)
            l is String
                ? PrintedLine(l[0], int.parse(l.substring(1)), 0, 0)
                : PrintedLine('T', (l as List)[0] as int, l[1] as int, l[2] as int),
        ],
    ];
    final rules = (j['rules'] as List? ?? const []).cast<String>();
    final ruleAyat = [for (final _ in rules) <int>[]];
    final marks = j['tajweed'] as List? ?? const [];
    for (var i = 0; i < marks.length; i++) {
      for (final m in marks[i] as List) {
        final r = (m as List)[0] as int;
        if (r >= 0 && r < rules.length && (ruleAyat[r].isEmpty || ruleAyat[r].last != i)) ruleAyat[r].add(i);
      }
    }
    final words = <int>[];
    for (final s in surahs) {
      for (var a = 1; a <= s.ayat; a++) {
        var text = ayat[s.start + a - 1].runes.toList(); // code points, never UTF-16 units
        if (a == 1) text = text.sublist(basmala[s.number - 1]);
        words.add(wordCount(text));
      }
    }
    return Core._(
      surahs,
      ayat,
      basmala,
      (j['pages'] as List).cast<int>(),
      (j['juz'] as List).cast<int>(),
      lines,
      words,
      [
        for (final c in j['credits'] as List? ?? const [])
          Credit(c['name'] as String, c['version'] as String, c['url'] as String, c['licence'] as String),
      ],
      rules,
      ruleAyat,
    );
  }

  static Future<Core> open(String path) async => Core.parse(utf8.decode(gzip.decode(await File(path).readAsBytes())));

  final List<Surah> surahs;
  final List<String> ayat;
  final List<int> basmala;
  final List<int> pages; // index of the first ayah of each page
  final List<int> juz; // index of the first ayah of each juz
  final List<List<PrintedLine>> lines; // per page
  final List<int> _words; // words in each ayah, without the basmala

  /// The words of an ayah, split as internal/quran.Words splits them: at a space not followed by a pause mark.
  static int wordCount(List<int> text) {
    var n = 1;
    for (var i = 0; i < text.length; i++) {
      if (text[i] == 0x20 && i + 1 < text.length && (text[i + 1] < 0x06D6 || text[i + 1] > 0x06DC)) n++;
    }
    return n;
  }

  /// "surah:ayah" of the ayah at [index].
  String keyAt(int index) {
    var s = surahs.length - 1;
    while (surahs[s].start > index) {
      s--;
    }
    return '${s + 1}:${index - surahs[s].start + 1}';
  }

  /// The page holding ayah index [index], from 1.
  int pageOf(int index) {
    var p = pages.length;
    while (pages[p - 1] > index) {
      p--;
    }
    return p;
  }

  /// The surah, from 1, of the ayah at [index].
  int surahOf(int index) {
    var s = surahs.length;
    while (surahs[s - 1].start > index) {
      s--;
    }
    return s;
  }

  /// The juz, from 1, holding ayah index [index].
  int juzOf(int index) {
    var j = juz.length;
    while (juz[j - 1] > index) {
      j--;
    }
    return j;
  }

  /// The text of an ayah as stored, without the basmala written before a surah's first ayah.
  String ayahText(int surah, int ayah) {
    final text = ayat[indexOf(surah, ayah)];
    return ayah == 1 ? String.fromCharCodes(text.runes.skip(basmala[surah - 1])) : text;
  }

  int indexOf(int surah, int ayah) => surahs[surah - 1].start + ayah - 1;

  /// The ayah of each of [count] drawn words on a printed line, as LineAyat does in Go. Empty for a heading or basmala.
  List<String> lineAyat(PrintedLine l, int count) {
    if (l.kind != 'T') return const [];
    var i = indexOf(l.surah, l.ayah), w = l.word;
    final out = <String>[];
    while (out.length < count) {
      out.add(keyAt(i));
      if (++w > _words[i]) {
        i++;
        w = 0;
      }
    }
    return out;
  }
}
