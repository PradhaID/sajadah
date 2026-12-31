import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../content/core.dart';
import '../khatam/plan.dart';
import '../prayer/settings.dart';
import '../words.dart';
import 'khatam.dart';
import 'palette.dart';
import 'prayer.dart';
import 'scene.dart';
import 'updates.dart';
import 'web_icons.dart';

/// The first screen: the next prayer and today's times, where reading stopped, and the ways into the Quran and the lessons.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.user,
    required this.core,
    required this.page,
    required this.onMenu,
    required this.onSettings,
    required this.onRead,
    required this.onContents,
    required this.khatam,
    required this.onKhatam,
    required this.onPage,
    required this.more,
  });
  final Directory user;
  final Core core;
  final int page; // the last page read
  final VoidCallback onMenu, onSettings, onRead, onKhatam;
  final Khatam khatam;

  /// Opens a page in the reader.
  final void Function(int page) onPage;

  /// Opens the contents on a tab: 0 surah, 1 juz, 2 search.
  final void Function(int tab) onContents;

  /// The smaller buttons at the end.
  final List<({IconData icon, String label, VoidCallback open})> more;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver, PrayerClock {
  @override
  PrayerSettings settings = PrayerSettings.empty();

  void _read() => setState(() => settings = PrayerSettings.open(widget.user));

  @override
  void initState() {
    super.initState();
    settings = PrayerSettings.open(widget.user);
    PrayerSettings.changes.addListener(_read);
  }

  @override
  void dispose() {
    PrayerSettings.changes.removeListener(_read);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = words, theme = Theme.of(context), text = theme.textTheme;
    final p = Palette.of(theme.brightness);
    final core = widget.core, first = core.pages[widget.page - 1];
    final surah = core.surahs[core.surahOf(first) - 1];
    final times = settings.position == null ? null : upcoming(), next = times?.next;

    Widget heading(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Text(s, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
    );
    Widget way(IconData icon, String title, String about, VoidCallback open) => Expanded(
      child: Card(
        child: InkWell(
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: p.brand, size: 30),
                const SizedBox(height: 12),
                Text(title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(about, style: text.bodySmall?.copyWith(color: p.soft)),
              ],
            ),
          ),
        ),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Column(
        children: [
          Material(
            color: p.brandDeep,
            child: Stack(
              children: [
                const Positioned.fill(child: BarArt()),
                SafeArea(
                  bottom: false,
                  child: IconTheme.merge(
                    data: const IconThemeData(color: Colors.white),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: Row(
                        children: [
                          IconButton(icon: const WebIconView(WebIcon.menu), tooltip: t.menu, onPressed: widget.onMenu),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(t.title, style: text.titleLarge?.copyWith(color: Colors.white)),
                          ),
                          IconButton(
                            icon: const Icon(Icons.search),
                            tooltip: t.search,
                            onPressed: () => widget.onContents(2),
                          ),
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
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                const ArchTop(),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const UpdateCard(),
                          if (next == null)
                            Card(
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                leading: Icon(Icons.schedule, color: p.brand),
                                title: Text(settings.position == null ? t.setPlace : t.prayerTimes),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => openPrayer(context, widget.user),
                              ),
                            )
                          else ...[
                            NextPrayerCard(next: next, onTap: () => openPrayer(context, widget.user)),
                            const SizedBox(height: 12),
                            PrayerStrip(
                              today: times!.today,
                              current: times.current,
                              onTap: () => openPrayer(context, widget.user),
                            ),
                          ],
                          const SizedBox(height: 12),
                          KhatamCard(khatam: widget.khatam, core: core, onOpen: widget.onKhatam, onRead: widget.onPage),
                          heading(t.explore),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                way(Icons.menu_book, t.surah, t.bySurah, () => widget.onContents(0)),
                                const SizedBox(width: 12),
                                way(Icons.bookmarks, t.juzTab, t.byJuz, () => widget.onContents(1)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Card(
                            color: p.tint,
                            elevation: 0,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      ExcludeSemantics(
                                        child: SizedBox.square(
                                          dimension: 60,
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              CircularProgressIndicator(
                                                value: widget.page / core.pages.length,
                                                strokeWidth: 6,
                                                color: p.brand,
                                                backgroundColor: p.goldLine.withValues(alpha: .45),
                                              ),
                                              Center(
                                                child: Text(
                                                  '${widget.page}',
                                                  textScaler: TextScaler.noScaling,
                                                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(t.lastRead, style: text.bodySmall?.copyWith(color: p.ink)),
                                            Text(
                                              surah.latin,
                                              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                                            ),
                                            Text(
                                              '${t.page(widget.page, core.pages.length)} · ${t.juz(core.juzOf(first))}',
                                              style: text.bodySmall?.copyWith(color: p.ink),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  FilledButton(
                                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                                    onPressed: widget.onRead,
                                    child: Text(t.continueReading),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final m in widget.more)
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: m.open,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                                      child: Column(
                                        children: [
                                          CircleAvatar(
                                            radius: 25,
                                            backgroundColor: p.paper,
                                            child: Icon(m.icon, color: p.brand),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(m.label, textAlign: TextAlign.center, style: text.bodySmall),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Skyline(color: p.tint, back: p.tint.withValues(alpha: .5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
