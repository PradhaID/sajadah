import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../prayer/alerts.dart';
import '../prayer/settings.dart';
import '../prayer/times.dart';
import '../words.dart';
import 'calendar.dart';
import 'palette.dart';
import 'place.dart';
import 'scene.dart';
import 'web_icons.dart';

/// Shows Prayer Times over the screen in use, or goes back to it when it is already open.
void openPrayer(BuildContext context, Directory user, {bool animate = true}) {
  final open = _PrayerPageState.route;
  if (open != null && open.isActive) return Navigator.popUntil(context, (r) => r == open);
  Navigator.push(
    context,
    animate
        ? MaterialPageRoute<void>(builder: (_) => PrayerPage(user: user))
        : PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => PrayerPage(user: user),
            transitionDuration: Duration.zero,
          ),
  );
}

/// Today's prayer times where the reader is. They are drawn at once from the last place found; finding a new one and
/// its name happen in the background.
class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key, required this.user});
  final Directory user;
  @override
  State<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<PrayerPage> with WidgetsBindingObserver, PlaceFinder, PrayerClock {
  @override
  late final settings = PrayerSettings.open(widget.user);

  /// The open Prayer Times screen, if any.
  static ModalRoute<Object?>? route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    route = ModalRoute.of(context);
  }

  @override
  void initState() {
    super.initState();
    refreshPlace();
  }

  Future<void> _settings() async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PrayerSettingsPage(settings: settings)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = words;
    if (settings.position == null) {
      return Scaffold(
        appBar: AppBar(flexibleSpace: const BarArt(), title: Text(t.prayerTimes)),
        body: askPlace(context),
      );
    }
    return Scaffold(body: _times(context));
  }

  Widget _times(BuildContext context) {
    final t = words, theme = Theme.of(context), text = theme.textTheme;
    final p = Palette.of(theme.brightness);
    final now = DateTime.now();
    final (:today, :next, :current) = upcoming();
    final position = settings.position!, place = settings.place;
    final small = text.bodySmall?.copyWith(color: p.soft);
    final card = MediaQuery.textScalerOf(context).scale(92) + 36;
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          flexibleSpace: const BarArt(),
          pinned: true,
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                place.isEmpty ? '${position.lat.toStringAsFixed(3)}, ${position.lng.toStringAsFixed(3)}' : place.first,
                style: text.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              if (place.length > 1)
                Text(
                  place.skip(1).join(', '),
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: Colors.white),
                ),
            ],
          ),
          actions: [
            if (locating)
              const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
              )
            else
              IconButton(tooltip: t.updateLocation, onPressed: locate, icon: const Icon(Icons.my_location)),
            IconButton(tooltip: t.prayerSettings, onPressed: _settings, icon: const WebIconView(WebIcon.settings)),
          ],
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 82 + card,
            child: Stack(
              children: [
                Positioned.fill(bottom: card / 2, child: const SkyArt()),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 4,
                  height: card - 4,
                  child: Center(child: next == null ? const SizedBox() : NextPrayerCard(next: next)),
                ),
              ],
            ),
          ),
        ),
        SliverSafeArea(
          top: false,
          sliver: SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            sliver: SliverList.list(
              children: [
                if (problem != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(problem!, style: TextStyle(color: theme.colorScheme.error)),
                  ),
                Card(
                  elevation: 0,
                  child: ListTile(
                    leading: WebIconView(WebIcon.calendar, color: p.brand),
                    title: Text(t.fullDate(now), style: text.titleSmall),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(builder: (_) => CalendarPage(user: widget.user)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                PrayerTable(today: today, current: current, settings: settings, adjustments: true),
                const SizedBox(height: 8),
                AlertSwitches(settings: settings),
                const SizedBox(height: 16),
                Text('${settings.method.name}: ${settings.method.angles}', style: small),
                const SizedBox(height: 6),
                Text(settings.method.hasImsak ? t.kemenagNote : t.calculatedNote, style: small),
                if (today.estimated)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(t.estimatedNote, style: small),
                  ),
                if (today.at[Prayer.sunrise] == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(t.noTimeNote, style: small),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A time as the phone writes it, never broken over two lines.
String clockText(BuildContext context, DateTime d) =>
    TimeOfDay.fromDateTime(d.toLocal()).format(context).replaceAll(' ', '\u00A0');

/// The times around now, kept up to date while the screen is open.
mixin PrayerClock<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  PrayerSettings get settings;
  Timer? _clock;

  /// Days of Ramadan near today ("2026-3-1"), for the methods whose Isha is later then.
  final _ramadan = <String>{};
  String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(seconds: 15), (_) => setState(() {}));
    _hijri();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(() {});
  }

  Future<void> _hijri() async {
    final now = DateTime.now();
    for (final m in {DateTime(now.year, now.month), DateTime(now.year, now.month, now.day + 1)}) {
      final h = await hijriMonth(m.year, m.month, 'en');
      if (h == null) continue;
      for (var i = 0; i < h.months.length; i++) {
        if (h.months[i] == 9) _ramadan.add('${m.year}-${m.month}-${i + 1}');
      }
    }
    if (mounted) setState(() {});
  }

  /// Today's times, the next prayer and the one whose time it is. Needs a position.
  ({DayTimes today, ({Prayer prayer, DateTime at})? next, ({Prayer prayer, DateTime? until})? current}) upcoming() {
    final now = DateTime.now();
    final days = [
      for (var i = -1; i < 2; i++)
        () {
          final d = DateTime(now.year, now.month, now.day + i);
          return settings.times(d, ramadan: _ramadan.contains(_key(d)));
        }(),
    ];
    return (today: days[1], next: nextPrayer(now, days), current: currentPrayer(now, days));
  }
}

/// Today's times. The prayer whose time it is now stands out: larger, on green, with when it ends.
class PrayerTable extends StatelessWidget {
  const PrayerTable({
    super.key,
    required this.today,
    required this.current,
    required this.settings,
    this.adjustments = false,
    this.onTap,
  });
  final DayTimes today;
  final ({Prayer prayer, DateTime? until})? current;
  final PrayerSettings settings;

  /// Whether to show the minutes the reader added or took away.
  final bool adjustments;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      child: Column(
        children: [
          for (final prayer in Prayer.values)
            if (prayer != Prayer.imsak || settings.method.hasImsak) _row(context, prayer),
        ],
      ),
    ),
  );

  Widget _row(BuildContext context, Prayer prayer) {
    final theme = Theme.of(context), text = theme.textTheme;
    final p = Palette.of(theme.brightness);
    final now = current?.prayer == prayer, until = current?.until;
    final at = today.at[prayer], adjust = adjustments ? settings.adjust[prayer] ?? 0 : 0;
    final style = now
        ? text.titleLarge?.copyWith(color: p.onBrand, fontWeight: FontWeight.w700)
        : text.titleMedium?.copyWith(fontWeight: FontWeight.w400);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: now ? 14 : 11),
      decoration: BoxDecoration(
        color: now ? p.brand : null,
        border: prayer == Prayer.isha || now ? null : Border(bottom: BorderSide(color: p.line)),
      ),
      child: MergeSemantics(
        child: Row(
          children: [
            Icon(_icons[prayer.index], size: now ? 28 : 22, color: now ? p.onBrand : p.gold),
            SizedBox(width: now ? 13 : 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(words.prayers[prayer.index], style: style),
                  if (now)
                    Text(
                      words.nowUntil(until == null ? null : clockText(context, until)),
                      style: text.bodySmall?.copyWith(color: p.onBrand),
                    ),
                ],
              ),
            ),
            if (adjust != 0)
              Padding(
                padding: const EdgeInsets.only(left: 8, right: 10),
                child: Text(signed(adjust), style: text.bodySmall?.copyWith(color: now ? p.onBrand : p.soft)),
              ),
            // Shrinks instead of breaking over lines when the text is very large.
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  at == null ? '—' : clockText(context, at),
                  style: style?.copyWith(fontSize: now ? 28 : null, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// In the order of the Prayer enum: night, first light, sunrise, the sun high, the sun lower, sunset, night.
  static const _icons = [
    Icons.nights_stay_outlined,
    Icons.brightness_4_outlined,
    Icons.wb_twilight,
    Icons.wb_sunny,
    Icons.wb_sunny_outlined,
    Icons.wb_twilight,
    Icons.nights_stay,
  ];
}

/// Today's times side by side for the first screen: icon, name, time. The prayer whose time it is now is on green.
/// Imsak is only on the Prayer Times page. Large text gets two lines of three.
class PrayerStrip extends StatelessWidget {
  const PrayerStrip({super.key, required this.today, required this.current, this.onTap});
  final DayTimes today;
  final ({Prayer prayer, DateTime? until})? current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final prayer in Prayer.values)
        if (prayer != Prayer.imsak) prayer,
    ];
    final wide = MediaQuery.textScalerOf(context).scale(10) > 13 ? 3 : shown.length;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              for (var i = 0; i < shown.length; i += wide)
                Row(children: [for (final prayer in shown.skip(i).take(wide)) Expanded(child: _cell(context, prayer))]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, Prayer prayer) {
    final theme = Theme.of(context), text = theme.textTheme;
    final p = Palette.of(theme.brightness);
    final now = current?.prayer == prayer, at = today.at[prayer];
    // "11:59 AM" is too wide for one cell, so AM or PM goes below.
    final clock = at == null ? ['—'] : clockText(context, at).split(RegExp(r'\s'));
    // Shrinks instead of breaking over lines.
    Widget line(String s, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(s, style: style),
    );
    return Semantics(
      selected: now,
      child: MergeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 10),
          decoration: BoxDecoration(color: now ? p.brand : null, borderRadius: BorderRadius.circular(10)),
          child: Column(
            children: [
              Icon(PrayerTable._icons[prayer.index], size: 20, color: now ? p.onBrand : p.gold),
              const SizedBox(height: 6),
              line(words.prayers[prayer.index], text.bodySmall?.copyWith(color: now ? p.onBrand : p.soft)),
              const SizedBox(height: 2),
              line(
                clock.first,
                text.titleSmall?.copyWith(
                  color: now ? p.onBrand : null,
                  fontWeight: now ? FontWeight.w800 : FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (clock.length > 1) line(clock.last, text.labelSmall?.copyWith(color: now ? p.onBrand : p.soft)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The next prayer, its time and how long until then.
class NextPrayerCard extends StatelessWidget {
  const NextPrayerCard({super.key, required this.next, this.onTap});
  final ({Prayer prayer, DateTime at}) next;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = words, theme = Theme.of(context), text = theme.textTheme;
    final p = Palette.of(theme.brightness);
    final left = next.at.difference(DateTime.now()) + const Duration(seconds: 59);
    return Card(
      elevation: p.dark ? 0 : 3,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              ClipOval(
                child: Container(
                  width: 64,
                  height: 64,
                  color: p.raised,
                  alignment: Alignment.bottomCenter,
                  child: OverflowBox(
                    maxWidth: 110,
                    alignment: const Alignment(.42, 1),
                    child: Skyline(color: p.brand, height: 62),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                // Shrinks instead of breaking over lines when the text is very large.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.nextPrayer,
                        style: text.bodySmall?.copyWith(color: p.gold, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${t.prayers[next.prayer.index]}  ${clockText(context, next.at)}',
                        style: text.headlineSmall?.copyWith(color: p.brand, fontWeight: FontWeight.w700),
                      ),
                      Text(t.until(left.inHours, left.inMinutes % 60), style: text.bodyMedium),
                    ],
                  ),
                ),
              ),
              if (onTap != null) Icon(Icons.chevron_right, color: p.soft),
            ],
          ),
        ),
      ),
    );
  }
}

/// "+2", "−3" or "0".
String signed(int n) => n > 0 ? '+$n' : (n < 0 ? '−${-n}' : '0');

/// Turns the notifications on, asking Android's permission at that moment, and says what is missing. With [each],
/// also a switch for every prayer.
class AlertSwitches extends StatefulWidget {
  const AlertSwitches({super.key, required this.settings, this.each = false});
  final PrayerSettings settings;
  final bool each;
  @override
  State<AlertSwitches> createState() => _AlertSwitchesState();
}

class _AlertSwitchesState extends State<AlertSwitches> with WidgetsBindingObserver {
  bool allowed = true, exact = true, refused = false;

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

  // Back from the phone's settings, where the answer can have changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _look();
  }

  Future<void> _look() async {
    try {
      final s = await alertChannel.invokeMapMethod<String, bool>('state');
      if (!mounted || s == null) return;
      setState(() {
        allowed = s['allowed']!;
        exact = s['exact']!;
        if (allowed) refused = false;
      });
    } on Object {
      // No such channel here.
    }
  }

  Future<void> _set(Set<Prayer> prayers) async {
    if (prayers.isNotEmpty && widget.settings.alerts.isEmpty) {
      var ok = false;
      try {
        ok = await alertChannel.invokeMethod<bool>('ask') ?? false;
      } on Object {
        // No such channel here.
      }
      if (!mounted) return;
      if (!ok) {
        return setState(() {
          allowed = false;
          refused = true;
        });
      }
    }
    setState(() => widget.settings.setAlerts(prayers));
    await saveAlerts(widget.settings);
    await _look();
  }

  @override
  Widget build(BuildContext context) {
    final t = words, on = widget.settings.alerts;
    final pad = EdgeInsets.symmetric(horizontal: widget.each ? 16 : 0);
    Widget missing(String text, String settings) => ListTile(
      contentPadding: pad,
      leading: Icon(Icons.info_outline, color: Theme.of(context).colorScheme.error),
      title: Text(text, style: Theme.of(context).textTheme.bodySmall),
      trailing: TextButton(onPressed: () => alertChannel.invokeMethod<bool>(settings), child: Text(t.phoneSettings)),
    );
    return Column(
      children: [
        SwitchListTile(
          contentPadding: pad,
          title: Text(t.alerts),
          subtitle: Text(t.alertsNote),
          value: on.isNotEmpty,
          onChanged: (v) => _set(v ? PrayerSettings.canAlert.toSet() : {}),
        ),
        if (!allowed && (refused || on.isNotEmpty))
          missing(t.alertsDenied, 'settings')
        else if (!exact && on.isNotEmpty)
          missing(t.alertsLate, 'exactSettings'),
        if (widget.each && on.isNotEmpty)
          for (final p in PrayerSettings.canAlert)
            SwitchListTile(
              contentPadding: const EdgeInsets.only(left: 32, right: 16),
              title: Text(t.prayers[p.index]),
              value: on.contains(p),
              onChanged: (v) => _set(v ? {...on, p} : ({...on}..remove(p))),
            ),
      ],
    );
  }
}

/// The convention, the start of Asr, and minutes added to or taken from each prayer.
class PrayerSettingsPage extends StatefulWidget {
  const PrayerSettingsPage({super.key, required this.settings});
  final PrayerSettings settings;
  @override
  State<PrayerSettingsPage> createState() => _PrayerSettingsPageState();
}

class _PrayerSettingsPageState extends State<PrayerSettingsPage> {
  void change(VoidCallback f) {
    setState(f);
    unawaited(saveAlerts(widget.settings));
  }

  @override
  Widget build(BuildContext context) {
    final t = words, text = Theme.of(context).textTheme, s = widget.settings;
    Widget heading(String h) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Text(h.toUpperCase(), style: text.labelSmall?.copyWith(letterSpacing: .8)),
    );
    final adjust = s.adjust;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(t.prayerSettings)),
      body: ListView(
        children: [
          if (s.position != null) ...[heading(t.alerts), AlertSwitches(settings: s, each: true)],
          heading(t.method),
          RadioGroup<String>(
            groupValue: s.method.id,
            onChanged: (id) => id == null ? null : change(() => s.setMethod(id)),
            child: Column(
              children: [
                for (final m in methods)
                  RadioListTile<String>(
                    value: m.id,
                    title: Text(m.name),
                    subtitle: Text('${t.methodAngles}: ${m.angles}'),
                  ),
              ],
            ),
          ),
          heading(t.asrMethod),
          RadioGroup<int>(
            groupValue: s.asrShadow,
            onChanged: (n) => n == null ? null : change(() => s.setAsr(n)),
            child: Column(
              children: [
                RadioListTile<int>(value: 1, title: Text(t.asrStandard)),
                RadioListTile<int>(value: 2, title: Text(t.asrHanafi)),
              ],
            ),
          ),
          heading(t.adjustments),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(t.adjustmentsNote, style: text.bodySmall),
          ),
          // Imsak follows Fajr.
          for (final p in Prayer.values.skip(1))
            ListTile(
              title: Text(t.prayers[p.index]),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton.outlined(
                    tooltip: t.minus(t.prayers[p.index]),
                    onPressed: (adjust[p] ?? 0) <= -PrayerSettings.most
                        ? null
                        : () => change(() => s.setAdjust(p, (adjust[p] ?? 0) - 1)),
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(signed(adjust[p] ?? 0), textAlign: TextAlign.center, style: text.titleMedium),
                  ),
                  IconButton.outlined(
                    tooltip: t.plus(t.prayers[p.index]),
                    onPressed: (adjust[p] ?? 0) >= PrayerSettings.most
                        ? null
                        : () => change(() => s.setAdjust(p, (adjust[p] ?? 0) + 1)),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton(
              onPressed: adjust.isEmpty ? null : () => change(s.clearAdjust),
              child: Text(t.resetAdjustments),
            ),
          ),
        ],
      ),
    );
  }
}
