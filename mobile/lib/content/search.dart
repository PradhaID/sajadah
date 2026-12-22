// A port of internal/web/search.go. Search works on simplified copies of the texts; what readers see always comes
// from the untouched originals.

import 'core.dart';

/// Plain letters for the accented letters of the translations.
final Map<int, int> _latin = () {
  final m = <int, int>{};
  const accented = {
    'a': 'āâáàä', 'i': 'īîíìï', 'u': 'ūûúùü', 'e': 'éèêëē', 'o': 'óòôöō', 'h': 'ḥḫ', 't': 'ṭ', 'd': 'ḍḏ', //
    's': 'ṣṡš', 'z': 'ẓżẕ', 'g': 'ġğ', 'n': 'ñ', 'c': 'ç',
  };
  accented.forEach((plain, letters) {
    for (final r in letters.runes) {
      m[r] = plain.codeUnitAt(0);
    }
  });
  return m;
}();

/// The words of a translation, lower case and plain. Apostrophes and soft hyphens inside a word are skipped.
List<List<String>> latinTokens(String text) {
  final out = <List<String>>[];
  final word = StringBuffer();
  void flush() {
    if (word.isNotEmpty) out.add([word.toString()]);
    word.clear();
  }

  for (var r in text.toLowerCase().runes) {
    r = _latin[r] ?? r;
    if (r >= 0x61 && r <= 0x7a) {
      word.writeCharCode(r);
    } else if (!"'’‘`ʿʾ\u00ad".runes.contains(r)) {
      flush();
    }
  }
  flush();
  return out;
}

/// The simplified forms of one Arabic word: without the small long-vowel signs, and with letters for them.
List<String>? arabicForms(List<int> word) {
  final short = <int>[], long = <int>[];
  for (var i = 0; i < word.length; i++) {
    final r = word[i];
    switch (r) {
      case 0x627 || 0x623 || 0x625 || 0x622 || 0x671:
        short.add(0x627);
        long.add(0x627);
      case 0x649 || 0x64A || 0x6CC:
        short.add(0x64A);
        long.add(0x64A);
      case 0x629 || 0x647 || 0x6C1:
        short.add(0x647);
        long.add(0x647);
      case 0x6A9:
        short.add(0x643);
        long.add(0x643);
      case 0x670: // small alef; directly after waw or alef maqsura it replaces that letter
        if (i > 0 && (word[i - 1] == 0x648 || word[i - 1] == 0x649) && long.isNotEmpty) long.removeLast();
        long.add(0x627);
      case 0x6E5:
        long.add(0x648);
      case 0x6E6 || 0x6E7:
        long.add(0x64A);
      case 0x621 || 0x624 || 0x626 || 0x640: // hamza is written in many ways; tatweel only stretches
        break;
      default:
        if (r >= 0x628 && r <= 0x648) {
          short.add(r);
          long.add(r);
        }
    }
  }
  if (short.isEmpty) return null;
  final s = String.fromCharCodes(short), l = String.fromCharCodes(long);
  return s == l ? [s] : [s, l];
}

class Hit {
  Hit(this.ayah, this.rank);
  final int ayah; // index in the core pack
  int rank;
}

List<Hit> _find(
  List<List<List<String>>> texts,
  List<List<String>> asked,
  bool inside,
  bool Function(String, String)? same,
) {
  final hits = <Hit>[];
  for (var i = 0; i < texts.length; i++) {
    final tokens = texts[i];
    final h = Hit(i, 0);
    final whole = List.filled(tokens.length * asked.length, false);
    for (var a = 0; a < asked.length; a++) {
      var best = 4;
      for (var n = 0; n < tokens.length; n++) {
        var rank = 4;
        for (final form in tokens[n]) {
          for (final want in asked[a]) {
            if (form == want || (same != null && same(form, want))) {
              rank = 1;
              whole[a * tokens.length + n] = true;
            } else if (form.startsWith(want)) {
              rank = rank < 2 ? rank : 2;
            } else if (inside && form.contains(want)) {
              rank = rank < 3 ? rank : 3;
            }
          }
        }
        best = best < rank ? best : rank;
      }
      h.rank = h.rank > best ? h.rank : best;
    }
    if (h.rank == 4) continue;
    for (var n = 0; asked.length > 1 && n + asked.length <= tokens.length; n++) {
      var phrase = true;
      for (var a = 0; a < asked.length; a++) {
        phrase = phrase && whole[a * tokens.length + n + a];
      }
      if (phrase) h.rank = 0;
    }
    hits.add(h);
  }
  mergeSort(hits);
  return hits;
}

/// A stable sort by rank, as Go's SortStableFunc.
void mergeSort(List<Hit> hits) {
  final byRank = [for (var r = 0; r < 4; r++) hits.where((h) => h.rank == r).toList()];
  hits
    ..clear()
    ..addAll(byRank.expand((x) => x));
}

String _withoutAlef(String s) => s.replaceAll('ا', '');

/// Simplified copies of the Arabic text and one translation, made once.
class SearchIndex {
  SearchIndex(Core core, List<String> translation, this.language)
    : arabic = [for (var i = 0; i < core.ayat.length; i++) _arabicWords(core, i)],
      latin = [for (final t in translation) latinTokens(t)];

  final String language;
  final List<List<List<String>>> arabic, latin;

  static List<List<String>> _arabicWords(Core core, int i) {
    var text = core.ayat[i].runes.toList();
    final s = core.surahOf(i);
    if (i == core.surahs[s - 1].start) text = text.sublist(core.basmala[s - 1]);
    final out = <List<String>>[];
    var start = 0;
    for (var n = 0; n <= text.length; n++) {
      final end =
          n == text.length ||
          (text[n] == 0x20 && n + 1 < text.length && (text[n + 1] < 0x06D6 || text[n + 1] > 0x06DC));
      if (end) {
        out.add(arabicForms(text.sublist(start, n)) ?? const []);
        start = n + 1;
      }
    }
    return out;
  }

  /// Ayat holding every word asked, best first. Arabic is searched when the query has Arabic letters.
  List<Hit> search(String q) {
    final asked = <List<String>>[];
    if (q.runes.any((r) => r >= 0x600 && r <= 0x6FF)) {
      for (final w in q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty)) {
        final forms = arabicForms(w.runes.toList());
        if (forms != null) asked.add(forms);
      }
      if (asked.isEmpty || (asked.length == 1 && asked[0][0].runes.length < 2)) return [];
      final a = asked.take(10).toList();
      final hits = _find(arabic, a, true, null);
      if (hits.isNotEmpty) return hits;
      return _find(arabic, a, false, (form, want) {
        final bare = _withoutAlef(want);
        return bare.runes.length > 1 && _withoutAlef(form) == bare;
      });
    }
    asked.addAll(latinTokens(q));
    if (asked.isEmpty || (asked.length == 1 && asked[0][0].length < 2)) return [];
    final a = asked.take(10).toList();
    // Indonesian puts prefixes before a word: sabar is also in bersabar.
    return _find(latin, a, language == 'id' && a[0][0].length > 2, null);
  }
}
