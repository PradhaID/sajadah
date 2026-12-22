import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'content/core.dart';
import 'content/manifest.dart';
import 'content/pages.dart';
import 'content/search.dart';
import 'content/store.dart';
import 'content/translation.dart';
import 'ui/contents.dart';
import 'ui/page_painter.dart';
import 'ui/settings.dart';
import 'words.dart';

/// Where packs are downloaded from. A debug build can point at a computer: --dart-define=CONTENT_URL=http://127.0.0.1:8765/packs/
const contentUrl = String.fromEnvironment('CONTENT_URL', defaultValue: 'https://quran.pradha.id/packs/');

void main() => runApp(const SajadahApp());

/// The chosen theme, set from the settings file once it is read.
final themeChoice = ValueNotifier(ThemeMode.system);

ThemeMode themeOf(Object? v) => switch (v) {
  'light' => ThemeMode.light,
  'dark' => ThemeMode.dark,
  _ => ThemeMode.system,
};

class SajadahApp extends StatelessWidget {
  const SajadahApp({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
      brightness: b,
      colorSchemeSeed: const Color(0xff0b6b3a),
      scaffoldBackgroundColor: b == Brightness.dark ? const Color(0xff121411) : const Color(0xfff4ecdd),
    );
    return ListenableBuilder(
      listenable: Listenable.merge([themeChoice, languageChoice]),
      builder: (context, _) => MaterialApp(
        title: 'Sajadah',
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        themeMode: themeChoice.value,
        home: const Start(),
      ),
    );
  }
}

/// Small settings kept in the user folder, which content updates never touch.
class Settings {
  Settings(this.file, this.values);
  final File file;
  final Map<String, dynamic> values;

  static Settings open(Directory user) {
    final f = File('${user.path}/settings.json');
    try {
      return Settings(f, jsonDecode(f.readAsStringSync()) as Map<String, dynamic>);
    } on Object {
      return Settings(f, {});
    }
  }

  int get page => (values['page'] as int?)?.clamp(1, 604) ?? 1;
  String get weight => values['weight'] == 'light' ? 'light' : 'bold';

  /// The chosen translation, or the standard one of the phone's language.
  String get translation => values['translation'] as String? ?? standardTranslation(appLanguage());

  void set(String key, Object value) {
    values[key] = value;
    file.parent.createSync(recursive: true);
    final tmp = File('${file.path}.tmp')..writeAsStringSync(jsonEncode(values), flush: true);
    tmp.renameSync(file.path);
  }
}

/// Notes by ayah ("2:255"), in the same form as the website's quran_notes, kept in the user folder.
class Notes {
  Notes(this.file, this.values);
  final File file;
  final Map<String, String> values;

  static Notes open(Directory user) {
    final f = File('${user.path}/notes.json');
    try {
      return Notes(f, (jsonDecode(f.readAsStringSync()) as Map<String, dynamic>).cast<String, String>());
    } on Object {
      return Notes(f, {});
    }
  }

  void set(String key, String text) {
    if (text.trim().isEmpty) {
      values.remove(key);
    } else {
      values[key] = text;
    }
    file.parent.createSync(recursive: true);
    final tmp = File('${file.path}.tmp')..writeAsStringSync(jsonEncode(values), flush: true);
    tmp.renameSync(file.path); // one step: a crash never leaves half a file
  }
}

/// Bookmarked ayat in the order they were added, kept in the user folder.
class Bookmarks {
  Bookmarks(this.file, this.keys);
  final File file;
  final List<String> keys;

  static Bookmarks open(Directory user) {
    final f = File('${user.path}/bookmarks.json');
    try {
      return Bookmarks(f, (jsonDecode(f.readAsStringSync()) as List).cast<String>());
    } on Object {
      return Bookmarks(f, []);
    }
  }

  bool has(String key) => keys.contains(key);

  void toggle(String key) {
    if (!keys.remove(key)) keys.add(key);
    file.parent.createSync(recursive: true);
    final tmp = File('${file.path}.tmp')..writeAsStringSync(jsonEncode(keys), flush: true);
    tmp.renameSync(file.path);
  }
}

/// Opens local content at once when it is there; otherwise offers the first download.
class Start extends StatefulWidget {
  const Start({super.key});
  @override
  State<Start> createState() => _StartState();
}

class _StartState extends State<Start> {
  ContentStore? store;
  Settings? settings;
  Manifest? remote;
  Core? core;
  PageFile? pages;
  Translation? translation;
  String? error;
  double? progress;

  List<String> get needed => ['core', 'pages-${settings!.weight}', 'translation-${settings!.translation}'];

  @override
  void initState() {
    super.initState();
    _begin();
  }

  Future<void> _begin() async {
    final root = await getApplicationSupportDirectory();
    store = ContentStore(root);
    settings = Settings.open(store!.user);
    themeChoice.value = themeOf(settings!.values['theme']);
    languageChoice.value = settings!.values['language'] as String?;
    final here = store!.installed(needed);
    if (here != null) return _open(here);
    await _ask();
  }

  Future<void> _ask() async {
    setState(() => error = null);
    try {
      final m = await ContentStore.fetchManifest(Uri.parse(contentUrl));
      setState(() => remote = m);
    } on Object {
      setState(() => error = 'offline');
    }
  }

  Future<void> _download() async {
    setState(() => progress = 0);
    try {
      await store!.sync(Uri.parse(contentUrl), remote!, needed, progress: (d, t) => setState(() => progress = d / t));
      await _open(store!.installed(needed)!);
    } on SyncError {
      setState(() {
        error = 'damaged';
        progress = null;
      });
    } on Object {
      setState(() {
        error = 'offline';
        progress = null;
      });
    }
  }

  /// Applies one setting. A choice whose pack is not on the phone is downloaded first; if that fails, the old
  /// choice stays and false is returned.
  Future<bool> change(String key, Object value) async {
    final old = settings!.values[key];
    settings!.set(key, value);
    themeChoice.value = themeOf(settings!.values['theme']);
    languageChoice.value = settings!.values['language'] as String?;
    if (key == 'theme' || key == 'tajweed') {
      setState(() {});
      return true;
    }
    var here = store!.installed(needed);
    if (here == null) {
      try {
        final m = await ContentStore.fetchManifest(Uri.parse(contentUrl));
        await store!.sync(Uri.parse(contentUrl), m, needed);
        here = store!.installed(needed);
      } on Object {
        here = null;
      }
    }
    if (here == null) {
      if (old == null) {
        settings!.values.remove(key);
        settings!.set('page', settings!.page); // saves the file without the key
      } else {
        settings!.set(key, old);
      }
      languageChoice.value = settings!.values['language'] as String?;
      return false;
    }
    await _open(here);
    return true;
  }

  Future<void> _open(Manifest m) async {
    final c = await Core.open(store!.file(m.pack('core')!).path);
    final p = await PageFile.open(store!.file(m.pack(needed[1])!).path);
    final t = await Translation.open(store!.file(m.pack(needed[2])!).path);
    setState(() {
      core = c;
      pages = p;
      translation = t;
    });
    unawaited(store!.clean());
    if (!_checked) unawaited(_update(m));
  }

  bool _checked = false;

  /// Once per launch, when online: fetches newer content in the background and switches to it when it is
  /// complete and checked. Reading never waits for this, and any failure keeps the content in use.
  Future<void> _update(Manifest now) async {
    _checked = true;
    try {
      final m = await ContentStore.fetchManifest(Uri.parse(contentUrl));
      if (m.version == now.version) return;
      await store!.sync(Uri.parse(contentUrl), m, needed);
      final here = store!.installed(needed);
      if (here != null && mounted) await _open(here);
    } on Object {
      // Offline or a failed download: try again next launch.
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = words;
    if (core != null && pages != null) {
      return Reader(
        key: ValueKey('${pages!.weight} ${translation!.id}'),
        onSettings: change,
        core: core!,
        pages: pages!,
        translation: translation!,
        settings: settings!,
        notes: Notes.open(store!.user),
        bookmarks: Bookmarks.open(store!.user),
      );
    }
    final m = remote;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.title, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),
              Text(t.firstRun, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              if (progress != null) ...[
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 8),
                Text('${t.downloading} ${(progress! * 100).round()}%'),
              ] else if (error != null) ...[
                Text(error == 'damaged' ? t.damaged : t.offline, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(onPressed: m == null ? _ask : _download, child: Text(t.retry)),
              ] else if (m != null)
                FilledButton(
                  onPressed: _download,
                  child: Text(t.download('${(store!.missing(m, needed) / 1e6).toStringAsFixed(1)} MB')),
                )
              else
                const CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}

/// The printed pages, turned right to left like a mushaf.
class Reader extends StatefulWidget {
  const Reader({
    super.key,
    required this.core,
    required this.pages,
    required this.translation,
    required this.settings,
    required this.notes,
    required this.bookmarks,
    required this.onSettings,
  });
  final Future<bool> Function(String key, Object value) onSettings;
  final Core core;
  final PageFile pages;
  final Translation translation;
  final Settings settings;
  final Notes notes;
  final Bookmarks bookmarks;
  @override
  State<Reader> createState() => _ReaderState();
}

class _ReaderState extends State<Reader> {
  late final paths = GlyphPaths(widget.pages);
  late final controller = PageController(initialPage: widget.settings.page - 1);
  late int current = widget.settings.page;
  final drawn = <int, List<DrawnLine>>{};

  List<DrawnLine> lines(int n) => drawn[n] ??= widget.pages.page(n);

  final boxes = <int, List<WordBox>>{};
  List<WordBox> boxesOf(int n) => boxes[n] ??= wordBoxes(
    lines(n),
    paths,
    (line, words) => widget.core.lineAyat(widget.core.lines[n - 1][line], words),
  );

  SearchIndex? _index;
  SearchIndex get index => _index ??= SearchIndex(widget.core, widget.translation.ayat, widget.translation.language);

  /// Opens the page of an ayah and marks it.
  void goTo(String key) {
    final [s, a] = key.split(':').map(int.parse).toList();
    final page = widget.core.pageOf(widget.core.indexOf(s, a));
    controller.jumpToPage(page - 1);
    setState(() => chosen = key);
  }

  Future<void> openContents() async {
    final key = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => Contents(
          core: widget.core,
          translation: widget.translation,
          index: () => index,
          bookmarks: widget.bookmarks.keys,
          notes: widget.notes.values,
          user: widget.bookmarks.file.parent,
        ),
      ),
    );
    if (key != null) goTo(key);
  }

  /// The chosen ayah, highlighted on its pages.
  String? chosen;

  /// The ayah under a tap, or the nearest word within a short reach.
  String? hit(int page, Offset at) {
    WordBox? best;
    var far = double.infinity;
    for (final b in boxesOf(page)) {
      final d = (b.rect.center - at).distance;
      if (b.rect.inflate(60).contains(at) && d < far) (best, far) = (b, d);
    }
    return best?.ayah;
  }

  Future<void> tapped(int page, Offset local, Size size) async {
    final full = pageSize(widget.pages, lines(page).length);
    final (scale, dx) = fit(full, size);
    final key = hit(page, Offset((local.dx - dx) / scale, local.dy / scale));
    if (key == null) return setState(() => chosen = null); // a tap beside the text clears the choice
    setState(() => chosen = key);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      barrierColor: Colors.black.withValues(alpha: .08), // the chosen ayah stays clear above the sheet
      builder: (_) => AyahSheet(
        ayah: key,
        core: widget.core,
        translation: widget.translation,
        notes: widget.notes,
        bookmarks: widget.bookmarks,
      ),
    );
    // The ayah stays chosen after the sheet closes, until another tap.
  }

  Surah surahOf(int page) => widget.core.surahs[widget.core.surahOf(widget.core.pages[page - 1]) - 1];

  @override
  Widget build(BuildContext context) {
    final t = words;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final count = widget.pages.pageCount;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
              child: Row(
                children: [
                  IconButton(icon: const Icon(Icons.menu), tooltip: t.contents, onPressed: openContents),
                  Text(surahOf(current).latin, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(width: 8),
                  // The surah's Arabic name is its title, not Quran text.
                  Text(
                    surahOf(current).arabic,
                    textDirection: TextDirection.rtl,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(color: Theme.of(context).colorScheme.primary),
                  ),
                  const Spacer(),
                  Text('$current', style: Theme.of(context).textTheme.titleSmall),
                  // The language to switch to, as a flag, like the website's chip.
                  IconButton(
                    tooltip: t.switchLanguage,
                    onPressed: () async {
                      final ok = await widget.onSettings('language', appLanguage() == 'id' ? 'en' : 'id');
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(words.offline)));
                      }
                    },
                    icon: Text(appLanguage() == 'id' ? '🇬🇧' : '🇮🇩', style: const TextStyle(fontSize: 20)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.tune),
                    tooltip: t.settings,
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => SettingsPage(
                          values: widget.settings.values,
                          credits: widget.core.credits,
                          onChange: (k, v) async {
                            final ok = await widget.onSettings(k, v);
                            if (mounted) setState(() {});
                            return ok;
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: controller,
                reverse: true, // page 1 on the right, the next page comes from the left
                itemCount: count,
                onPageChanged: (i) {
                  setState(() => current = i + 1);
                  widget.settings.set('page', i + 1);
                },
                itemBuilder: (context, i) => Semantics(
                  label: t.page(i + 1, count),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    padding: const EdgeInsets.fromLTRB(10, 16, 10, 8),
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xff1b1d19) : const Color(0xfffffdf6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: LayoutBuilder(
                      builder: (context, box) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) => tapped(i + 1, d.localPosition, box.biggest),
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: PagePainter(
                              lines: lines(i + 1),
                              paths: paths,
                              dark: dark,
                              tajweed: widget.settings.values['tajweed'] as bool? ?? true,
                              heading: (s) => (widget.core.surahs[s - 1].latin, widget.core.surahs[s - 1].arabic),
                              marked: chosen == null ? const [] : bands(boxesOf(i + 1), chosen!),
                            ),
                            size: Size.infinite,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(t.page(current, count), style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        ),
      ),
    );
  }
}

/// An ayah's details: its place in its surah and the reader's note.
class AyahSheet extends StatefulWidget {
  const AyahSheet({
    super.key,
    required this.ayah,
    required this.core,
    required this.translation,
    required this.notes,
    required this.bookmarks,
  });
  final String ayah;
  final Core core;
  final Translation translation;
  final Notes notes;
  final Bookmarks bookmarks;
  @override
  State<AyahSheet> createState() => _AyahSheetState();
}

class _AyahSheetState extends State<AyahSheet> {
  late final note = TextEditingController(text: widget.notes.values[widget.ayah] ?? '');

  @override
  void dispose() {
    widget.notes.set(widget.ayah, note.text);
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = words;
    final [s, a] = widget.ayah.split(':').map(int.parse).toList();
    final surah = widget.core.surahs[s - 1], share = a / surah.ayat;
    final text = Theme.of(context).textTheme;
    // The whole sheet scrolls and can be pulled up to nearly full height, so the note is reachable after any
    // translation, also while the keyboard is open.
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: .55,
        minChildSize: .3,
        maxChildSize: .95,
        builder: (context, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            Row(
              children: [
                Expanded(child: Text('${surah.latin} · ${widget.ayah}', style: text.titleLarge)),
                IconButton(
                  tooltip: t.bookmark,
                  isSelected: widget.bookmarks.has(widget.ayah),
                  icon: const Icon(Icons.bookmark_border),
                  selectedIcon: const Icon(Icons.bookmark),
                  onPressed: () => setState(() => widget.bookmarks.toggle(widget.ayah)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('${t.ayahOf(a, surah.ayat)} · ${(share * 100).round()}%', style: text.bodySmall),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(value: share, minHeight: 4),
            ),
            const SizedBox(height: 16),
            // The translation exactly as published, then its footnotes and its credit.
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.translation.ayat[widget.core.indexOf(s, a)], style: text.bodyLarge?.copyWith(height: 1.55)),
                if (widget.translation.notes[widget.core.indexOf(s, a)].isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(widget.translation.notes[widget.core.indexOf(s, a)], style: text.bodySmall),
                ],
                const SizedBox(height: 8),
                Text(widget.translation.credit, style: text.labelSmall?.copyWith(color: text.bodySmall?.color)),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Text(t.note.toUpperCase(), style: text.labelSmall?.copyWith(letterSpacing: .8)),
            const SizedBox(height: 8),
            TextField(
              controller: note,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(hintText: t.noteHint, border: const OutlineInputBorder()),
              onChanged: (v) => widget.notes.set(widget.ayah, v),
            ),
          ],
        ),
      ),
    );
  }
}
