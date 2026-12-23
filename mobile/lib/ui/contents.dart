import 'package:material_ui/material_ui.dart';

import 'dart:io';

import '../content/core.dart';
import '../content/search.dart';
import '../content/translation.dart';
import '../words.dart';
import 'tracing.dart';
import 'scene.dart';

/// Surah list, search, bookmarks and notes. Closes with the ayah ("2:255") to open.
class Contents extends StatefulWidget {
  const Contents({
    super.key,
    required this.core,
    required this.translation,
    required this.index,
    required this.bookmarks,
    required this.notes,
    this.user,
    this.tab = 0,
  });
  final int tab; // the one shown first: surah, juz or search
  final Directory? user; // where tracing progress is kept
  final Core core;
  final Translation translation;
  final SearchIndex Function() index;
  final List<String> bookmarks;
  final Map<String, String> notes;

  @override
  State<Contents> createState() => _ContentsState();
}

class _ContentsState extends State<Contents> {
  final query = TextEditingController();
  List<Hit> hits = const [];
  String? jump; // an address typed as 2:255

  Core get core => widget.core;

  void _search(String q) {
    final m = RegExp(r'^\s*(\d{1,3})\s*[:.]\s*(\d{1,3})\s*$').firstMatch(q);
    String? k;
    if (m != null) {
      final s = int.parse(m[1]!), a = int.parse(m[2]!);
      if (s >= 1 && s <= 114 && a >= 1 && a <= core.surahs[s - 1].ayat) k = '$s:$a';
    }
    setState(() {
      jump = k;
      hits = q.trim().length < 2 ? const [] : widget.index().search(q);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = words;
    final text = Theme.of(context).textTheme;
    Widget ayahTile(String key, String body) => ListTile(
      title: Text('${core.surahs[int.parse(key.split(':')[0]) - 1].latin} · $key'),
      subtitle: Text(body, maxLines: 2, overflow: TextOverflow.ellipsis),
      onTap: () => Navigator.pop(context, key),
    );
    String keyOf(int i) => core.keyAt(i);
    int indexOfKey(String k) {
      final [s, a] = k.split(':').map(int.parse).toList();
      return core.indexOf(s, a);
    }

    // A slim divider before each surah that starts in a new juz, as on the website.
    final surahRows = <Widget>[];
    var lastJuz = 0;
    for (final s in core.surahs) {
      final j = core.juzOf(s.start);
      if (j != lastJuz) {
        surahRows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Row(
              children: [
                Text(t.juz(j).toUpperCase(), style: text.labelSmall?.copyWith(letterSpacing: .8)),
                const SizedBox(width: 12),
                const Expanded(child: Divider(height: 1)),
              ],
            ),
          ),
        );
        lastJuz = j;
      }
      surahRows.add(
        ListTile(
          leading: CircleAvatar(radius: 16, child: Text('${s.number}', style: text.labelMedium)),
          title: Text(s.latin),
          subtitle: Text('${s.meaning(appLanguage())} · ${t.ayat(s.ayat)}'),
          trailing: Text(s.arabic, textDirection: TextDirection.rtl, style: text.titleMedium),
          onTap: () => Navigator.pop(context, '${s.number}:1'),
        ),
      );
    }

    return DefaultTabController(
      length: 3,
      initialIndex: widget.tab,
      child: Scaffold(
        appBar: AppBar(
          flexibleSpace: const BarArt(),
          title: Text(t.contents),
          actions: [
            if (widget.user != null)
              IconButton(
                icon: const Icon(Icons.draw),
                tooltip: t.writing,
                onPressed: () =>
                    Navigator.push(context, MaterialPageRoute(builder: (_) => TracingPage(user: widget.user!))),
              ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: t.surah),
              Tab(text: t.juzTab),
              Tab(text: t.search),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ListView(children: surahRows),
            ListView(
              children: [
                for (final (i, start) in core.juz.indexed)
                  ListTile(
                    leading: CircleAvatar(radius: 16, child: Text('${i + 1}', style: text.labelMedium)),
                    title: Text(t.juz(i + 1)),
                    subtitle: Text('${core.surahs[core.surahOf(start) - 1].latin} · ${core.keyAt(start)}'),
                    trailing: Text('${t.pageShort} ${core.pageOf(start)}', style: text.bodySmall),
                    onTap: () => Navigator.pop(context, core.keyAt(start)),
                  ),
              ],
            ),
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: TextField(
                    controller: query,
                    onChanged: _search,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: t.searchHint,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                if (jump != null) ayahTile(jump!, widget.translation.ayat[indexOfKey(jump!)]),
                if (hits.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(t.found(hits.length), style: text.bodySmall),
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    itemCount: hits.length.clamp(0, 300),
                    itemBuilder: (_, i) => ayahTile(keyOf(hits[i].ayah), widget.translation.ayat[hits[i].ayah]),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
