import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'content/core.dart';
import 'content/lessons.dart';
import 'content/manifest.dart';
import 'content/pages.dart';
import 'content/search.dart';
import 'content/store.dart';
import 'content/translation.dart';
import 'ui/calendar.dart';
import 'ui/contents.dart';
import 'ui/guide.dart';
import 'ui/home.dart';
import 'ui/khatam.dart';
import 'ui/learn.dart';
import 'ui/about.dart';
import 'ui/page_painter.dart';
import 'ui/palette.dart';
import 'ui/prayer.dart';
import 'ui/qibla.dart';
import 'ui/settings.dart';
import 'ui/tracing.dart';
import 'ui/updates.dart';
import 'ui/web_icons.dart';
import 'khatam/plan.dart';
import 'prayer/alerts.dart';
import 'prayer/settings.dart';
import 'words.dart';
import 'ui/scene.dart';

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
    ThemeData theme(Brightness b) => Palette.of(b).theme();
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

  /// How much of the screen's width a page takes: 0.7, 0.85 or 1 (the default).
  double get size => switch (values['size']) {
    0.7 => 0.7,
    0.85 => 0.85,
    _ => 1.0,
  };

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

/// The packs the reader needs, with [translation] in place of the chosen one.
List<String> packsFor(Settings s, {String? translation}) => [
  'core',
  'pages-${s.weight}',
  'translation-${translation ?? s.translation}',
];

/// The phone's language can change while the app is closed, perhaps offline, and with it the standard translation.
/// Then the one already on the phone is used, so that a reader who has the Quran never meets the download again.
String? spareTranslation(ContentStore store, Settings s) {
  if (store.installed(packsFor(s)) != null) return null;
  for (final id in translationNames.keys) {
    if (store.installed(packsFor(s, translation: id)) != null) return id;
  }
  return null;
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
  final lessons = ValueNotifier<Lessons?>(null);
  String? error;
  double? progress;

  /// The translation in use while the one that fits a newly changed phone language is not here yet.
  String? spare;

  List<String> get needed => packsFor(settings!, translation: spare);

  @override
  void initState() {
    super.initState();
    alertChannel.setMethodCallHandler((call) async {
      if (call.method == 'tapped') await _tapped();
    });
    _begin();
  }

  /// A tapped notification opens Prayer Times. When it also started the app, that comes before the Quran page.
  Future<void> _tapped({bool animate = true}) async {
    if (store == null || !await alertTapped() || !mounted) return; // while starting, _begin asks
    openPrayer(context, store!.user, animate: animate);
  }

  Future<void> _begin() async {
    final root = await getApplicationSupportDirectory();
    store = ContentStore(root);
    settings = Settings.open(store!.user);
    themeChoice.value = themeOf(settings!.values['theme']);
    languageChoice.value = settings!.values['language'] as String?;
    unawaited(saveAlerts(PrayerSettings.open(store!.user)));
    await _tapped(animate: false);
    spare = spareTranslation(store!, settings!);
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
    if (key == 'theme' || key == 'tajweed' || key == 'size') {
      setState(() {});
      return true;
    }
    final held = spare;
    spare = null;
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
      spare = held;
      if (old == null) {
        settings!.values.remove(key);
        settings!.set('page', settings!.page); // saves the file without the key
      } else {
        settings!.set(key, old);
      }
      languageChoice.value = settings!.values['language'] as String?;
      return false;
    }
    if (key == 'language') unawaited(saveAlerts(PrayerSettings.open(store!.user)));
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
    unawaited(_lessons(m));
    unawaited(store!.clean());
    if (!_checked) unawaited(_update(m));
  }

  /// Opens the lessons pack when it is on the phone; otherwise fetches it in the background. Reading never waits.
  Future<void> _lessons(Manifest m) async {
    try {
      var here = m;
      final p = m.pack('lessons');
      if (p == null) return;
      if (!store!.file(p).existsSync() || store!.file(p).lengthSync() != p.size) {
        await store!.sync(Uri.parse(contentUrl), m, [...needed, 'lessons']);
        here = store!.installed(needed) ?? m;
      }
      final q = here.pack('lessons')!;
      lessons.value = await Lessons.open(store!.file(q).path);
    } on Object {
      // Offline or damaged: the Learn screen says so, and the next launch tries again.
    }
  }

  bool _checked = false;

  /// Once per launch, when online: fetches newer content in the background and switches to it when it is
  /// complete and checked. Reading never waits for this, and any failure keeps the content in use.
  Future<void> _update(Manifest now) async {
    _checked = true;
    try {
      final m = await ContentStore.fetchManifest(Uri.parse(contentUrl));
      if (m.version == now.version && spare == null) return;
      await store!.sync(Uri.parse(contentUrl), m, [...packsFor(settings!), if (m.pack('lessons') != null) 'lessons']);
      if (store!.installed(packsFor(settings!)) != null) spare = null;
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
      return Shell(
        onSettings: change,
        core: core!,
        pages: pages!,
        translation: translation!,
        settings: settings!,
        notes: Notes.open(store!.user),
        bookmarks: Bookmarks.open(store!.user),
        lessons: lessons,
        user: store!.user,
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
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset('assets/icon.png', width: 96, height: 96),
              ),
              const SizedBox(height: 16),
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

/// The four places at the bottom of the screen, and the menu beside them.
class Shell extends StatefulWidget {
  const Shell({
    super.key,
    required this.core,
    required this.pages,
    required this.translation,
    required this.settings,
    required this.notes,
    required this.bookmarks,
    required this.onSettings,
    required this.lessons,
    required this.user,
  });
  final ValueNotifier<Lessons?> lessons;
  final Directory user;
  final Future<bool> Function(String key, Object value) onSettings;
  final Core core;
  final PageFile pages;
  final Translation translation;
  final Settings settings;
  final Notes notes;
  final Bookmarks bookmarks;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final scaffold = GlobalKey<ScaffoldState>();
  var reader = GlobalKey<_ReaderState>();
  int tab = 0; // home, Quran, qibla, calendar
  bool menuOpen = false;

  // Other letters or another translation need a new reader; the tab in use stays.
  @override
  void didUpdateWidget(Shell old) {
    super.didUpdateWidget(old);
    if (old.core != widget.core || old.pages != widget.pages || old.translation != widget.translation) {
      reader = GlobalKey<_ReaderState>();
      _index = null;
    }
  }

  late final khatam = Khatam.open(widget.user);

  // Asks Google Play for a newer version now and each time the app is opened again.
  late final AppLifecycleListener _opened;

  @override
  void initState() {
    super.initState();
    _opened = AppLifecycleListener(onResume: () => unawaited(appUpdates.look()));
    unawaited(appUpdates.look());
  }

  @override
  void dispose() {
    _opened.dispose();
    super.dispose();
  }

  SearchIndex? _index;
  SearchIndex get index => _index ??= SearchIndex(widget.core, widget.translation.ayat, widget.translation.language);

  /// Closes the menu and shows one of the four places.
  void show(int to) {
    Navigator.pop(context);
    setState(() => tab = to);
  }

  void go(Widget Function() page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page()));

  Future<void> switchLanguage() async {
    final ok = await widget.onSettings('language', appLanguage() == 'id' ? 'en' : 'id');
    if (!ok && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(words.offline)));
  }

  void openSettings() => go(
    () => SettingsPage(
      values: widget.settings.values,
      credits: widget.core.credits,
      user: widget.user,
      onChange: (k, v) async {
        final ok = await widget.onSettings(k, v);
        if (mounted) setState(() {});
        return ok;
      },
    ),
  );

  Widget bookmarksPage() {
    final t = words;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(t.bookmarks)),
      body: widget.bookmarks.keys.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(t.noBookmarks, textAlign: TextAlign.center),
              ),
            )
          : ListView(
              children: [
                for (final k in widget.bookmarks.keys)
                  ListTile(
                    leading: const Icon(Icons.bookmark),
                    title: Text('${widget.core.surahs[int.parse(k.split(':')[0]) - 1].latin} $k'),
                    subtitle: Text(
                      widget.translation.ayat[widget.core.indexOf(
                        int.parse(k.split(':')[0]),
                        int.parse(k.split(':')[1]),
                      )],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => openAyah(k),
                  ),
              ],
            ),
    );
  }

  Widget learnPage() {
    final colours = widget.pages.colours, dark = widget.pages.dark;
    return ValueListenableBuilder(
      valueListenable: widget.lessons,
      builder: (_, l, _) => LearnPage(
        lessons: l,
        core: widget.core,
        translation: widget.translation,
        colours: colours,
        dark: dark,
        open: openAyah,
      ),
    );
  }

  /// Opens the contents on a tab (0 surah, 1 juz, 2 search), then the ayah chosen there.
  Future<void> openContents([int tab = 0]) async {
    final key = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => Contents(
          core: widget.core,
          translation: widget.translation,
          tab: tab,
          index: () => index,
          bookmarks: widget.bookmarks.keys,
          notes: widget.notes.values,
          user: widget.bookmarks.file.parent,
        ),
      ),
    );
    if (key != null) openAyah(key);
  }

  /// Goes back to the reader from any screen and opens an ayah there.
  void openAyah(String key) {
    Navigator.popUntil(context, (r) => r.isFirst);
    setState(() => tab = 1);
    reader.currentState?.goTo(key);
  }

  /// Goes back to the reader from any screen and opens a page there.
  void openPage(int page) {
    Navigator.popUntil(context, (r) => r.isFirst);
    setState(() => tab = 1);
    reader.currentState?.goToPage(page);
  }

  Widget khatamPage() => KhatamPage(khatam: khatam, core: widget.core, page: widget.settings.page, onRead: openPage);

  void push(Widget Function() page) {
    Navigator.pop(context); // the menu
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page()));
  }

  Widget menu() {
    final t = words;
    final colours = widget.pages.colours, dark = widget.pages.dark;
    return NavigationDrawer(
      onDestinationSelected: (_) {},
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 16, 16, 10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset('assets/icon.png', width: 40, height: 40),
              ),
              const SizedBox(width: 12),
              Text(t.title, style: Theme.of(context).textTheme.titleLarge),
            ],
          ),
        ),
        ListTile(leading: const Icon(Icons.home_outlined), title: Text(t.home), onTap: () => show(0)),
        ListTile(
          leading: const Icon(Icons.menu_book),
          title: Text(t.contents),
          onTap: () {
            Navigator.pop(context);
            openContents();
          },
        ),
        ListTile(
          leading: const Icon(Icons.bookmark_border),
          title: Text(t.bookmarks),
          onTap: () => push(bookmarksPage),
        ),
        ListTile(leading: const Icon(Icons.flag_outlined), title: Text(t.khatam), onTap: () => push(khatamPage)),
        ListTile(leading: const Icon(Icons.school), title: Text(t.learn), onTap: () => push(learnPage)),
        ListTile(
          leading: const Icon(Icons.palette_outlined),
          title: Text(t.guide),
          onTap: () => push(
            () => TajweedGuidePage(
              core: widget.core,
              translation: widget.translation,
              colours: colours,
              dark: dark,
              open: openAyah,
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.pause_circle_outline),
          title: Text(t.signs),
          onTap: () => push(() => WaqfPage(core: widget.core, translation: widget.translation, open: openAyah)),
        ),
        ListTile(leading: const WebIconView(WebIcon.calendar), title: Text(t.calendar), onTap: () => show(3)),
        ListTile(
          leading: const Icon(Icons.schedule),
          title: Text(t.prayerTimes),
          onTap: () {
            Navigator.pop(context);
            openPrayer(context, widget.user);
          },
        ),
        ListTile(leading: const Icon(Icons.explore_outlined), title: Text(t.qibla), onTap: () => show(2)),
        const Divider(indent: 16, endIndent: 16),
        ListTile(
          leading: const Icon(Icons.draw),
          title: Text(t.writing),
          onTap: () => push(() => TracingPage(user: widget.user)),
        ),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(t.about),
          onTap: () => push(() => const AboutPage()),
        ),
      ],
    );
  }

  /// The notes, by ayah; one opens its ayah in the reader.
  void openNotes() {
    final t = words;
    final notes = widget.notes.values.entries.toList()
      ..sort(
        (a, b) => widget.core
            .indexOf(a.key.split(':').map(int.parse).first, a.key.split(':').map(int.parse).last)
            .compareTo(
              widget.core.indexOf(b.key.split(':').map(int.parse).first, b.key.split(':').map(int.parse).last),
            ),
      );
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(flexibleSpace: const BarArt(), title: Text(t.notes)),
          body: notes.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(t.noNotes, textAlign: TextAlign.center),
                  ),
                )
              : ListView(
                  children: [
                    for (final e in notes)
                      ListTile(
                        title: Text('${widget.core.surahs[int.parse(e.key.split(':')[0]) - 1].latin} ${e.key}'),
                        subtitle: Text(e.value, maxLines: 3, overflow: TextOverflow.ellipsis),
                        onTap: () => openAyah(e.key),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = words;
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    void menuTap() => scaffold.currentState?.openDrawer();
    return PopScope(
      canPop: tab == 0 || menuOpen, // Back closes the menu, then goes home, then leaves the app
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => tab = 0);
      },
      child: Scaffold(
        key: scaffold,
        drawer: menu(),
        onDrawerChanged: (open) => setState(() => menuOpen = open),
        drawerEnableOpenDragGesture: false, // an edge drag turns pages and goes back
        // The reader stays alive beside the others, at its page. The others start again when shown, so that the
        // compass rests while it is not seen.
        body: IndexedStack(
          index: tab == 1 ? 0 : 1,
          sizing: StackFit.expand,
          children: [
            Reader(
              key: reader,
              core: widget.core,
              pages: widget.pages,
              translation: widget.translation,
              settings: widget.settings,
              notes: widget.notes,
              bookmarks: widget.bookmarks,
              khatam: khatam,
              onLanguage: switchLanguage,
              onMenu: menuTap,
              onNotes: openNotes,
              onSettings: openSettings,
            ),
            switch (tab) {
              2 => QiblaPage(user: widget.user),
              3 => CalendarPage(user: widget.user),
              0 => HomePage(
                user: widget.user,
                core: widget.core,
                page: widget.settings.page,
                onMenu: menuTap,
                onSettings: openSettings,
                onRead: () => setState(() => tab = 1),
                onContents: openContents,
                khatam: khatam,
                onKhatam: () => go(khatamPage),
                onPage: openPage,
                more: [
                  (icon: Icons.school, label: t.learn, open: () => go(learnPage)),
                  (icon: Icons.bookmark, label: t.bookmarks, open: () => go(bookmarksPage)),
                  (icon: Icons.edit_note, label: t.notes, open: openNotes),
                  (icon: Icons.draw, label: t.writingShort, open: () => go(() => TracingPage(user: widget.user))),
                ],
              ),
              _ => const SizedBox(),
            },
          ],
        ),
        // Not while reading: a page needs the height for its fifteen lines.
        bottomNavigationBar: tab == 1
            ? null
            : NavigationBar(
                height: wide ? 48 : 64,
                labelBehavior: wide
                    ? NavigationDestinationLabelBehavior.alwaysHide
                    : NavigationDestinationLabelBehavior.alwaysShow,
                selectedIndex: tab,
                onDestinationSelected: (i) => setState(() => tab = i),
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.home_outlined),
                    selectedIcon: const Icon(Icons.home),
                    label: t.home,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.menu_book_outlined),
                    selectedIcon: const Icon(Icons.menu_book),
                    label: t.quran,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.explore_outlined),
                    selectedIcon: const Icon(Icons.explore),
                    label: t.compass,
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.calendar_month_outlined),
                    selectedIcon: const Icon(Icons.calendar_month),
                    label: t.calendar,
                  ),
                ],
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
    required this.khatam,
    required this.onLanguage,
    required this.onMenu,
    required this.onNotes,
    required this.onSettings,
  });
  final Khatam khatam;
  final VoidCallback onLanguage, onMenu, onNotes, onSettings;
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

  /// Opens the page of an ayah and marks it.
  void goTo(String key) {
    final [s, a] = key.split(':').map(int.parse).toList();
    final page = widget.core.pageOf(widget.core.indexOf(s, a));
    controller.jumpToPage(page - 1);
    setState(() => chosen = key);
  }

  void goToPage(int page) => controller.jumpToPage(page - 1);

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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              // The website's reader bar: deep green with white icons and text, in light and dark themes.
              Container(
                margin: const EdgeInsets.fromLTRB(8, 6, 8, 2),
                decoration: BoxDecoration(
                  color: Palette.of(Theme.of(context).brightness).brandDeep,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: IconTheme.merge(
                  data: const IconThemeData(color: Colors.white),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
                    child: Row(
                      children: [
                        IconButton(icon: const WebIconView(WebIcon.menu), tooltip: t.menu, onPressed: widget.onMenu),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  surahOf(current).latin,
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Colors.white),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              // The surah's Arabic name is its title, not Quran text.
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    surahOf(current).arabic,
                                    textDirection: TextDirection.rtl,
                                    style: Theme.of(context).textTheme.titleSmall
                                        ?.copyWith(color: const Color(0xffe3c77c)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text('$current', style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Colors.white)),
                        // The language to switch to, as a flag, like the website's chip.
                        IconButton(
                          tooltip: t.switchLanguage,
                          onPressed: widget.onLanguage,
                          icon: Text(appLanguage() == 'id' ? '🇬🇧' : '🇮🇩', style: const TextStyle(fontSize: 20)),
                        ),
                        IconButton(icon: const WebIconView(WebIcon.notes), tooltip: t.notes, onPressed: widget.onNotes),
                        IconButton(
                          icon: const WebIconView(WebIcon.settings),
                          tooltip: t.settings,
                          onPressed: widget.onSettings,
                        ),
                      ],
                    ),
                  ),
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
                        color: Palette.of(Theme.of(context).brightness).paper,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      // The page fills the width times the chosen size, and scrolls when that is taller than the
                      // screen, as in landscape. It is never shrunk to fit the height.
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final full = pageSize(widget.pages, lines(i + 1).length);
                          final size = Size(
                            box.maxWidth,
                            box.maxWidth * widget.settings.size * full.height / full.width,
                          );
                          return SingleChildScrollView(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (d) => tapped(i + 1, d.localPosition, size),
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
                                  size: size,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                constraints: const BoxConstraints(minHeight: 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text(t.page(current, count), style: Theme.of(context).textTheme.bodySmall),
                    KhatamMark(khatam: widget.khatam, page: current, pages: count),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What Copy and Share give for an ayah, laid out as on the website: the text and translation unchanged, the ayah's
/// address, and the sources.
String ayahToShare(Core core, Translation translation, String ayah) {
  final [s, a] = ayah.split(':').map(int.parse).toList();
  return [
    '${core.ayahText(s, a)} ($ayah)',
    '',
    translation.ayat[core.indexOf(s, a)],
    '',
    'Sajadah $ayah: ${sitePage('/$ayah')}',
    'Teks Al-Quran / Quran text: Tanzil Project, https://tanzil.net',
    translation.credit,
  ].join('\n');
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

  bool copied = false;
  Timer? reset;

  /// The icon turns into a tick for a moment: a message at the bottom would be hidden behind this sheet.
  Future<void> copy() async {
    await Clipboard.setData(ClipboardData(text: ayahToShare(widget.core, widget.translation, widget.ayah)));
    if (!mounted) return;
    setState(() => copied = true);
    reset?.cancel();
    reset = Timer(const Duration(seconds: 2), () => setState(() => copied = false));
  }

  Future<void> send() async {
    if (!await shareText(ayahToShare(widget.core, widget.translation, widget.ayah))) await copy();
  }

  @override
  void dispose() {
    reset?.cancel();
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
                Semantics(
                  liveRegion: true,
                  child: IconButton(
                    tooltip: copied ? t.copied : t.copyAyah,
                    icon: Icon(copied ? Icons.check : Icons.copy),
                    onPressed: copy,
                  ),
                ),
                IconButton(tooltip: t.shareAyah, icon: const Icon(Icons.share_outlined), onPressed: send),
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
