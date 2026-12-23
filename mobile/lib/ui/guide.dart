import 'package:material_ui/material_ui.dart';

import '../content/core.dart';
import '../content/translation.dart';
import '../words.dart';
import 'scene.dart';

/// Opens the reader at an ayah ("2:255").
typedef OpenAyah = void Function(String key);

/// A colour swatch for a tajweed rule, from the page pack's colours (0 is the ink, rules start at 1).
Widget swatch(BuildContext context, List<int> colours, List<int> dark, int rule) {
  final c = Theme.of(context).brightness == Brightness.dark ? dark : colours;
  return Container(
    width: 18,
    height: 18,
    decoration: BoxDecoration(color: Color(rule + 1 < c.length ? c[rule + 1] : 0xff888888), shape: BoxShape.circle),
  );
}

/// Every tajweed rule the annotation data marks, with its colour and how many ayat hold it.
class TajweedGuidePage extends StatelessWidget {
  const TajweedGuidePage({
    super.key,
    required this.core,
    required this.translation,
    required this.colours,
    required this.dark,
    required this.open,
  });
  final Core core;
  final Translation translation;
  final List<int> colours, dark;
  final OpenAyah open;

  @override
  Widget build(BuildContext context) {
    final t = words;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(t.guide)),
      body: ListView(
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text(t.guideAbout)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(t.notReviewed, style: Theme.of(context).textTheme.bodySmall),
          ),
          for (var r = 0; r < core.rules.length; r++)
            ListTile(
              leading: swatch(context, colours, dark, r),
              title: Text(t.rule(core.rules[r])),
              subtitle: Text(t.examples(core.ruleAyat[r].length)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => AyahList(
                    title: t.rule(core.rules[r]),
                    ayat: core.ruleAyat[r],
                    core: core,
                    translation: translation,
                    open: open,
                    lead: swatch(context, colours, dark, r),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Ayat that show something, each opening the reader there. The Arabic is seen on its page, never retyped.
class AyahList extends StatelessWidget {
  const AyahList({
    super.key,
    required this.title,
    required this.ayat,
    required this.core,
    required this.translation,
    required this.open,
    this.lead,
  });
  final String title;
  final List<int> ayat;
  final Core core;
  final Translation translation;
  final OpenAyah open;
  final Widget? lead;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(title)),
      body: ListView.builder(
        itemCount: ayat.length.clamp(0, 200),
        itemBuilder: (context, i) {
          final key = core.keyAt(ayat[i]);
          final s = core.surahs[int.parse(key.split(':')[0]) - 1];
          return ListTile(
            leading: lead,
            title: Text('${s.latin} $key'),
            subtitle: Text(translation.ayat[ayat[i]], maxLines: 2, overflow: TextOverflow.ellipsis),
            onTap: () => open(key),
          );
        },
      ),
    );
  }
}

/// A waqf sign: its code point and names.
class WaqfSign {
  const WaqfSign(this.char, this.en, this.id);
  final int char;
  final String en, id;
}

/// The seven waqf signs printed in this text (as the website's /waqf lists them).
const waqfSigns = [
  WaqfSign(0x06D6, 'Small ṣad-lam-ya', 'Shad-lam-ya kecil'),
  WaqfSign(0x06D7, 'Small qaf-lam-ya', 'Qaf-lam-ya kecil'),
  WaqfSign(0x06D8, 'Small mim', 'Mim kecil'),
  WaqfSign(0x06D9, 'Small lam-alif', 'Lam-alif kecil'),
  WaqfSign(0x06DA, 'Small jim', 'Jim kecil'),
  WaqfSign(0x06DB, 'Three dots', 'Tiga titik'),
  WaqfSign(0x06DC, 'Small sin', 'Sin kecil'),
];

/// Where each sign appears: its count and the ayat that hold it, read from the text.
(int, List<int>) signPlaces(Core core, int char) {
  var n = 0;
  final at = <int>[];
  for (var i = 0; i < core.ayat.length; i++) {
    var here = 0;
    for (final c in core.ayat[i].runes) {
      if (c == char) here++;
    }
    if (here > 0) {
      n += here;
      at.add(i);
    }
  }
  return (n, at);
}

class WaqfPage extends StatelessWidget {
  const WaqfPage({super.key, required this.core, required this.translation, required this.open});
  final Core core;
  final Translation translation;
  final OpenAyah open;

  @override
  Widget build(BuildContext context) {
    final t = words;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(t.signs)),
      body: ListView(
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text(t.signsAbout)),
          ...signTiles(context, core, translation, open),
        ],
      ),
    );
  }
}

List<Widget> signTiles(BuildContext context, Core core, Translation translation, OpenAyah open) {
  final t = words;
  return [
    for (final s in waqfSigns)
      Builder(
        builder: (context) {
          final (n, at) = signPlaces(core, s.char);
          final name = t.id ? s.id : s.en;
          return ListTile(
            title: Text(name),
            subtitle: Text('${t.times(n)} · U+${s.char.toRadixString(16).toUpperCase().padLeft(4, '0')}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => AyahList(title: name, ayat: at, core: core, translation: translation, open: open),
              ),
            ),
          );
        },
      ),
  ];
}
