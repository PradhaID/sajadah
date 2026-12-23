import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../content/core.dart';
import '../content/translation.dart';
import '../content/waqf_text.dart';
import '../words.dart';
import 'palette.dart';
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

/// The explanations of the waqf signs, the same as on the website's /waqf page.
final _waqf = jsonDecode(waqfJson) as Map<String, dynamic>;
String _say(Object? both) => (both as Map<String, dynamic>)[words.id ? 'id' : 'en'] as String;
List<Map<String, dynamic>> _all(String key) => (_waqf[key] as List).cast<Map<String, dynamic>>();

/// The code points of the waqf signs printed in this text, from stop to continue.
List<int> get waqfSigns => [for (final s in _all('signs')) s['code'] as int];

/// What a sign asks, as a traffic light: red to stop, green to go on. Always shown with words. The website has the same
/// colours (internal/web/src/app.css).
Color adviceColour(String advice, Brightness b) {
  final (light, dark) = switch (advice) {
    'stop' => (0xffb3261e, 0xffff9a90),
    'rather-stop' => (0xffa34700, 0xffffb27a),
    'either' => (0xff755b00, 0xfff0cf5a),
    'rather-go' => (0xff4a6b12, 0xffb5d86a),
    'go' => (0xff17702f, 0xff6fdc8c),
    'pause' => (0xff1f5fa8, 0xff8fc1ff),
    _ => (0xff6b6a60, 0xffb0b5a8),
  };
  return Color(b == Brightness.dark ? dark : light);
}

/// The colour of the sign's circle, brighter than words can be, and of the letters on it; the same in light and dark.
(Color, Color) adviceLamp(String advice) => switch (advice) {
  'stop' => (const Color(0xffd0342c), const Color(0xffffffff)),
  'rather-stop' => (const Color(0xffee8434), const Color(0xff1c1a14)),
  'either' => (const Color(0xfff4c82e), const Color(0xff1c1a14)),
  'rather-go' => (const Color(0xffa5cd45), const Color(0xff1c1a14)),
  'go' => (const Color(0xff24823e), const Color(0xffffffff)),
  'pause' => (const Color(0xff2f6cbd), const Color(0xffffffff)),
  _ => (const Color(0xff6b6a60), const Color(0xffffffff)),
};

/// Where each sign appears: its count and the ayat that hold it, read from the text. A small sin on a letter (2:245, 7:69)
/// is about that letter, not a stop: the text writes stop signs after a space.
(int, List<int>) signPlaces(Core core, int char) {
  var n = 0;
  final at = <int>[];
  for (var i = 0; i < core.ayat.length; i++) {
    var here = 0, before = 0;
    for (final c in core.ayat[i].runes) {
      if (c == char && (char != 0x06DC || before == 0x20)) here++;
      before = c;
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
    final t = words, text = Theme.of(context).textTheme;
    final soft = text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    Widget title(String key) => Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 8),
      child: Semantics(header: true, child: Text(_say(_waqf[key]), style: text.titleMedium)),
    );
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(t.signs)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Text(_say(_waqf['intro'])),
            const SizedBox(height: 10),
            Text(t.signsAbout, style: soft),
            const SizedBox(height: 4),
            Text(t.signsNote, style: soft),
            const SizedBox(height: 12),
            ...signTiles(context, core, translation, open),
            title('moreTitle'),
            Text(_say(_waqf['moreAbout'])),
            const SizedBox(height: 8),
            for (final s in _all('more')) _SignCard(s),
            title('kindsTitle'),
            for (final k in _all('kinds'))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_say(k['name']), style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text(_say(k['text'])),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The printed signs with their meaning; a tap lists the ayat that have them.
List<Widget> signTiles(BuildContext context, Core core, Translation translation, OpenAyah open) => [
  for (final s in _all('signs'))
    Builder(
      builder: (context) {
        final (n, at) = signPlaces(core, s['code'] as int);
        return _SignCard(
          s,
          count: n,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  AyahList(title: _say(s['name']), ayat: at, core: core, translation: translation, open: open),
            ),
          ),
        );
      },
    ),
];

/// One sign: its letters on its colour, what it asks, and why.
class _SignCard extends StatelessWidget {
  const _SignCard(this.sign, {this.count, this.onTap});
  final Map<String, dynamic> sign;
  final int? count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), text = theme.textTheme, p = Palette.of(theme.brightness);
    final advice = sign['advice'] as String, colour = adviceColour(advice, theme.brightness);
    final (lamp, onLamp) = adviceLamp(advice);
    final small = text.bodySmall?.copyWith(color: p.soft);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: lamp, shape: BoxShape.circle),
                  child: Text(
                    sign['mark'] as String,
                    textDirection: TextDirection.rtl,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: 24, height: 1.2, color: onLamp),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_say(sign['name']), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        _say(sign['label'] ?? (_waqf['advice'] as Map<String, dynamic>)[advice]),
                        style: text.labelLarge?.copyWith(color: colour, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(_say(sign['text'])),
                      if (sign['note'] != null) ...[const SizedBox(height: 6), Text(_say(sign['note']), style: small)],
                      if (count != null) ...[const SizedBox(height: 6), Text(words.times(count!), style: small)],
                    ],
                  ),
                ),
                if (onTap != null) Icon(Icons.chevron_right, color: p.soft),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
