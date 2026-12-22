import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

/// One drawn line: a surah heading, or words placed along a line moved by [left] and stretched by [scale].
/// Each word is [glyph, dx, dy, rule] repeated, in font units, y up; x adds up through the line.
class DrawnLine {
  DrawnLine.heading(this.heading) : scale = 1, left = 0, words = const [];
  DrawnLine(this.scale, this.left, this.words) : heading = 0;
  final int heading;
  final double scale, left;
  final List<Int32List> words;
}

/// A page pack: a head, 604 pages and the outline of every glyph, unpacked on a background isolate.
class PageFile {
  PageFile._(this.weight, this.core, this.width, this.colours, this.dark, this._pages, this.outlines);

  final String weight, core; // core: SHA-256 of the core content these drawings belong to
  final int width; // font units
  final List<int> colours, dark; // ARGB by rule; 0 is the ink
  final List<String> _pages;
  final Map<int, Int32List> outlines;

  static Future<PageFile> open(String path) => Isolate.run(() => parse(gzip.decode(File(path).readAsBytesSync())));

  /// Reads an unpacked page pack. Throws when it is incomplete or an outline is malformed.
  static PageFile parse(List<int> plain) {
    final lines = const LineSplitter().convert(utf8.decode(plain));
    final head = jsonDecode(lines[0]) as Map<String, dynamic>;
    final pages = head['pages'] as int, glyphs = (head['glyphs'] as List).cast<int>();
    if (head['format'] != 1 || lines.length != 1 + pages + glyphs.length) {
      throw const FormatException('the page pack is incomplete');
    }
    final outlines = <int, Int32List>{};
    for (var i = 0; i < glyphs.length; i++) {
      final ops = Int32List.fromList((jsonDecode(lines[1 + pages + i]) as List).cast<int>());
      _check(ops);
      outlines[glyphs[i]] = ops;
    }
    int argb(String hex) => 0xff000000 | int.parse(hex.substring(1), radix: 16);
    return PageFile._(
      head['weight'] as String,
      head['core_sha256'] as String,
      head['width'] as int,
      [for (final c in head['colours'] as List) argb(c as String)],
      [for (final c in head['colours_dark'] as List) argb(c as String)],
      lines.sublist(1, 1 + pages),
      outlines,
    );
  }

  static void _check(Int32List ops) {
    var i = 0;
    while (i < ops.length) {
      final op = ops[i];
      if (op < 0 || op > 4) throw const FormatException('bad outline');
      i += 1 + const [2, 2, 4, 6, 0][op];
    }
    if (i != ops.length) throw const FormatException('bad outline');
  }

  int get pageCount => _pages.length;

  /// Page [n], from 1.
  List<DrawnLine> page(int n) => [
    for (final l in jsonDecode(_pages[n - 1]) as List)
      l is int
          ? DrawnLine.heading(l)
          : DrawnLine(((l as List)[0] as num).toDouble(), (l[1] as num).toDouble(), [
              for (final w in l[2] as List) Int32List.fromList((w as List).cast<int>()),
            ]),
  ];
}
