import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../content/core.dart';
import '../khatam/plan.dart';
import '../prayer/alerts.dart';
import '../prayer/settings.dart';
import '../words.dart';
import 'palette.dart';
import 'scene.dart';

/// Saves the notifications again after the plan changed: today's reminder goes once today's pages are read.
void khatamChanged(Khatam k) => unawaited(saveAlerts(PrayerSettings.open(k.file.parent)));

/// The surah and juz a page begins in.
String pagePlace(Core core, int page) {
  final first = core.pages[page - 1];
  return '${core.surahs[core.surahOf(first) - 1].latin} · ${words.juz(core.juzOf(first))}';
}

/// The plan on Home: today's pages, or the way to make a plan.
class KhatamCard extends StatelessWidget {
  const KhatamCard({super.key, required this.khatam, required this.core, required this.onOpen, required this.onRead});
  final Khatam khatam;
  final Core core;
  final VoidCallback onOpen;

  /// Opens a page in the reader.
  final void Function(int page) onRead;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Khatam.changes,
    builder: (context, _, _) {
      final t = words, theme = Theme.of(context), text = theme.textTheme, p = Palette.of(theme.brightness);
      final k = khatam, now = DateTime.now(), pages = core.pages.length;
      if (!k.active || k.finished(pages)) {
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: Icon(k.active ? Icons.check_circle : Icons.flag_outlined, color: p.brand),
            title: Text(t.khatam),
            subtitle: Text(k.active ? t.khatamDone : t.khatamShort),
            trailing: const Icon(Icons.chevron_right),
            onTap: onOpen,
          ),
        );
      }
      final left = k.leftToday(now, pages);
      return Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.khatam,
                        style: text.bodySmall?.copyWith(color: p.gold, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Icon(Icons.chevron_right, color: p.soft),
                  ],
                ),
                Text(
                  left == 0 ? t.todayRead : t.pagesLeft(left),
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  left == 0 ? t.daysLeft(k.daysLeft(now)) : t.readTo(k.goal(now, pages)),
                  style: text.bodySmall?.copyWith(color: p.soft),
                ),
                const SizedBox(height: 10),
                ExcludeSemantics(child: LinearProgressIndicator(value: k.read / pages, minHeight: 4)),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: () => onRead(k.read + 1), child: Text(t.readFrom(k.read + 1))),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Makes a plan, and shows and changes the one in use.
class KhatamPage extends StatefulWidget {
  const KhatamPage({super.key, required this.khatam, required this.core, required this.page, required this.onRead});
  final Khatam khatam;
  final Core core;
  final int page; // the page now open in the reader
  final void Function(int page) onRead;
  @override
  State<KhatamPage> createState() => _KhatamPageState();
}

class _KhatamPageState extends State<KhatamPage> with WidgetsBindingObserver {
  int days = 30;
  bool here = false; // begin at the page in the reader, not at page 1

  /// Whether this phone can show the reminder; null where there are no notifications at all.
  bool? allowed;
  bool refused = false;

  Khatam get k => widget.khatam;
  int get pages => widget.core.pages.length;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _look();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Another day, or back from the phone's settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _look();
  }

  Future<void> _look() async {
    try {
      final s = await alertChannel.invokeMapMethod<String, bool>('state', {'kind': 'khatam'});
      if (!mounted) return;
      setState(() {
        allowed = s?['allowed'];
        if (allowed ?? false) refused = false;
      });
    } on Object {
      if (mounted) setState(() => allowed = null); // no such channel here
    }
  }

  void change(VoidCallback f) {
    setState(f);
    khatamChanged(k);
  }

  Future<void> _remind(bool on) async {
    if (on) {
      var ok = false;
      try {
        ok = await alertChannel.invokeMethod<bool>('ask', {'kind': 'khatam'}) ?? false;
      } on PlatformException {
        // Stays off.
      }
      if (!mounted) return;
      if (!ok) {
        return setState(() {
          allowed = false;
          refused = true;
        });
      }
    }
    change(() => k.setReminder(on: on));
    await _look();
  }

  Future<void> _stop() async {
    final t = words;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.endPlan),
        content: Text(t.endPlanAbout),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.cancel)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(t.endPlan)),
        ],
      ),
    );
    if (yes == true && mounted) change(k.stop);
  }

  /// A value with a button on each side. A null action rests its button.
  Widget step(String value, String less, VoidCallback? onLess, String more, VoidCallback? onMore) => Row(
    children: [
      IconButton.outlined(tooltip: less, onPressed: onLess, icon: const Icon(Icons.remove)),
      Expanded(
        child: Semantics(
          liveRegion: true,
          child: Text(value, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        ),
      ),
      IconButton.outlined(tooltip: more, onPressed: onMore, icon: const Icon(Icons.add)),
    ],
  );

  Widget heading(String h) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(h.toUpperCase(), style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: .8)),
  );

  static const most = 730;

  Widget endStep(DateTime now, int n, void Function(int days) set) {
    final t = words;
    return step(
      t.fullDate(DateTime(now.year, now.month, now.day + n - 1)),
      t.dayEarlier,
      n <= 1 ? null : () => set(n - 1),
      t.dayLater,
      n >= most ? null : () => set(n + 1),
    );
  }

  List<Widget> making(DateTime now) {
    final t = words, text = Theme.of(context).textTheme;
    final from = here ? widget.page : 1;
    final daily = ((pages - from + 1) / days).ceil();
    return [
      Text(t.khatamAbout, style: text.bodyLarge),
      heading(t.finishOn),
      Wrap(
        spacing: 8,
        children: [
          for (final n in const [30, 60, 90, 120])
            ChoiceChip(label: Text(t.days(n)), selected: days == n, onSelected: (_) => setState(() => days = n)),
        ],
      ),
      const SizedBox(height: 8),
      endStep(now, days, (n) => setState(() => days = n)),
      if (widget.page > 1) ...[
        heading(t.beginAt),
        RadioGroup<bool>(
          groupValue: here,
          onChanged: (v) => setState(() => here = v ?? false),
          child: Column(
            children: [
              RadioListTile<bool>(value: false, contentPadding: EdgeInsets.zero, title: Text(t.pageN(1))),
              RadioListTile<bool>(
                value: true,
                contentPadding: EdgeInsets.zero,
                title: Text(t.pageN(widget.page)),
                subtitle: Text(pagePlace(widget.core, widget.page)),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 16),
      Text(t.perDay(daily), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      if (daily >= 5) Text(t.perPrayer((daily / 5).round()), style: text.bodyMedium),
      const SizedBox(height: 16),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: () => change(() => k.start(DateTime.now(), from: from, days: days)),
        child: Text(t.startPlan),
      ),
    ];
  }

  List<Widget> running(DateTime now) {
    final t = words, theme = Theme.of(context), text = theme.textTheme;
    final left = k.leftToday(now, pages), goal = k.goal(now, pages), late = k.late(now);
    final at = k.remindAt;
    return [
      Text(
        left == 0 ? t.todayRead : t.pagesLeft(left),
        style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      if (left > 0) Text('${t.readTo(goal)} (${pagePlace(widget.core, goal)})', style: text.bodyLarge),
      const SizedBox(height: 16),
      ExcludeSemantics(child: LinearProgressIndicator(value: k.read / pages, minHeight: 6)),
      const SizedBox(height: 6),
      Text(k.read < k.from ? t.noneRead : t.pagesRead(k.read, pages), style: text.bodySmall),
      const SizedBox(height: 16),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: () => widget.onRead(k.read + 1),
        child: Text(t.readFrom(k.read + 1)),
      ),
      const SizedBox(height: 8),
      Text(t.markHow, style: text.bodySmall),
      heading(t.finishOn),
      if (late)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(t.latePlan, style: text.bodyMedium),
        ),
      endStep(now, k.daysLeft(now), (n) => change(() => k.setDays(DateTime.now(), n))),
      if (!late) Text(t.daysLeft(k.daysLeft(now)), textAlign: TextAlign.center, style: text.bodySmall),
      heading(t.lastPageRead),
      step(
        k.read < k.from ? t.noneRead : '${k.read}',
        t.pageLess,
        k.read < k.from ? null : () => change(() => k.mark(DateTime.now(), k.read - 1)),
        t.pageMore,
        () => change(() => k.mark(DateTime.now(), k.read + 1)),
      ),
      if (allowed != null) ...[
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(t.remind),
          subtitle: Text(t.remindAbout),
          value: k.reminds,
          onChanged: _remind,
        ),
        if (allowed == false && (refused || k.reminds))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.info_outline, color: theme.colorScheme.error),
            title: Text(t.alertsDenied, style: text.bodySmall),
            trailing: TextButton(
              onPressed: () => alertChannel.invokeMethod<bool>('settings'),
              child: Text(t.phoneSettings),
            ),
          ),
        if (k.reminds)
          step(
            MaterialLocalizations.of(context).formatTimeOfDay(
              TimeOfDay(hour: at ~/ 60, minute: at % 60),
              alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
            ),
            t.halfHourEarlier,
            () => change(() => k.setReminder(at: at - 30)),
            t.halfHourLater,
            () => change(() => k.setReminder(at: at + 30)),
          ),
      ],
      const SizedBox(height: 24),
      TextButton(onPressed: _stop, child: Text(t.endPlan)),
    ];
  }

  List<Widget> finished() {
    final t = words, theme = Theme.of(context);
    return [
      const SizedBox(height: 24),
      Icon(Icons.check_circle, size: 56, color: Palette.of(theme.brightness).brand),
      const SizedBox(height: 16),
      Text(t.khatamDone, textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
      const SizedBox(height: 24),
      FilledButton(onPressed: () => change(k.stop), child: Text(t.newPlan)),
      const SizedBox(height: 8),
      // The last tap can be a wrong one.
      TextButton(onPressed: () => change(() => k.mark(DateTime.now(), k.read - 1)), child: Text(t.notYet)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(words.khatam)),
      body: ListView(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: !k.active
                      ? making(now)
                      : k.finished(pages)
                      ? finished()
                      : running(now),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Under a page in the reader, while a plan runs: marks the plan as read up to this page.
class KhatamMark extends StatelessWidget {
  const KhatamMark({super.key, required this.khatam, required this.page, required this.pages});
  final Khatam khatam;
  final int page, pages;

  void _mark(BuildContext context) {
    final t = words, k = khatam, before = k.read;
    k.mark(DateTime.now(), page);
    khatamChanged(k);
    final left = k.leftToday(DateTime.now(), pages);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 6),
          content: Text(
            k.finished(pages)
                ? t.khatamDone
                : left == 0
                ? t.todayRead
                : t.pagesLeft(left),
          ),
          action: SnackBarAction(
            label: t.undo,
            onPressed: () {
              k.mark(DateTime.now(), before);
              khatamChanged(k);
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Khatam.changes,
    builder: (context, _, _) {
      final t = words, k = khatam;
      if (!k.active || k.finished(pages) || page < k.from) return const SizedBox();
      if (page <= k.read) {
        final p = Palette.of(Theme.of(context).brightness);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check, size: 16, color: p.brand),
            const SizedBox(width: 4),
            Text(t.alreadyRead, style: Theme.of(context).textTheme.bodySmall),
          ],
        );
      }
      return TextButton.icon(
        // No taller than the row it is in: a page needs the height for its fifteen lines.
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 32),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          textStyle: Theme.of(context).textTheme.labelMedium,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.standard,
        ),
        onPressed: () => _mark(context),
        icon: const Icon(Icons.check, size: 18),
        label: Text(t.readToHere),
      );
    },
  );
}
