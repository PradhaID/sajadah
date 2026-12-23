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

/// Today's prayer times where the reader is. They are drawn at once from the last place found; finding a new one and
/// its name happen in the background.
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

class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key, required this.user});
  final Directory user;
  @override
  State<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<PrayerPage> with WidgetsBindingObserver, PlaceFinder {
  @override
  late final settings = PrayerSettings.open(widget.user);
  Timer? clock;

  /// The open Prayer Times screen, if any.
  static ModalRoute<Object?>? route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    route = ModalRoute.of(context);
  }

  /// Days of Ramadan near today ("2026-3-1"), for the methods whose Isha is later then.
  final ramadan = <String>{};
  String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    clock = Timer.periodic(const Duration(seconds: 15), (_) => setState(() {}));
    _hijri();
    refreshPlace();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock?.cancel();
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
        if (h.months[i] == 9) ramadan.add('${m.year}-${m.month}-${i + 1}');
      }
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = words;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.prayerTimes),
        actions: [
          IconButton(
            tooltip: t.prayerSettings,
            icon: const Icon(Icons.tune),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => PrayerSettingsPage(settings: settings)),
              );
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      body: settings.position == null ? askPlace(context) : _times(context),
    );
  }

  Widget _times(BuildContext context) {
    final t = words, theme = Theme.of(context), text = theme.textTheme;
    final p = Palette.of(theme.brightness);
    final now = DateTime.now();
    final days = [
      for (var i = -1; i < 2; i++)
        () {
          final d = DateTime(now.year, now.month, now.day + i);
          return settings.times(d, ramadan: ramadan.contains(_key(d)));
        }(),
    ];
    final today = days[1], next = nextPrayer(now, days);
    String clockOf(DateTime d) => TimeOfDay.fromDateTime(d.toLocal()).format(context).replaceAll(' ', '\u00A0');
    final position = settings.position!, place = settings.place;
    final left = next == null ? Duration.zero : next.at.difference(now) + const Duration(seconds: 59);
    final small = text.bodySmall?.copyWith(color: p.soft);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 20),
          decoration: BoxDecoration(color: p.brandDeep, borderRadius: BorderRadius.circular(20)),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place.isEmpty
                                ? '${position.lat.toStringAsFixed(3)}, ${position.lng.toStringAsFixed(3)}'
                                : place.first,
                            style: text.titleMedium?.copyWith(color: Colors.white),
                          ),
                          if (place.length > 1)
                            Text(place.skip(1).join(', '), style: text.bodySmall?.copyWith(color: Colors.white70)),
                        ],
                      ),
                    ),
                    if (locating)
                      const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        ),
                      )
                    else
                      IconButton(
                        tooltip: t.updateLocation,
                        onPressed: locate,
                        icon: const Icon(Icons.my_location, color: Colors.white),
                      ),
                  ],
                ),
                if (next != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    '${t.prayers[next.prayer.index]}  ${clockOf(next.at)}',
                    style: text.headlineMedium?.copyWith(color: Colors.white),
                  ),
                  Text(
                    t.until(left.inHours, left.inMinutes % 60),
                    style: text.bodyMedium?.copyWith(color: Colors.white70),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(problem!, style: TextStyle(color: theme.colorScheme.error)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text(t.fullDate(now), style: text.titleSmall),
        ),
        for (final prayer in Prayer.values)
          if (prayer != Prayer.imsak || settings.method.hasImsak)
            _row(
              t.prayers[prayer.index],
              today.at[prayer] == null ? '—' : clockOf(today.at[prayer]!),
              settings.adjust[prayer] ?? 0,
              next != null && next.at == today.at[prayer] && next.prayer == prayer,
              p,
              text,
            ),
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
    );
  }

  Widget _row(String name, String time, int adjust, bool next, Palette p, TextTheme text) {
    final style = text.titleMedium?.copyWith(fontWeight: next ? FontWeight.w700 : FontWeight.w400);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: next ? p.chosen : null,
        borderRadius: next ? BorderRadius.circular(12) : null,
        border: next ? Border.all(color: p.gold) : Border(bottom: BorderSide(color: p.line)),
      ),
      child: Row(
        children: [
          Expanded(child: Text(name, style: style)),
          if (adjust != 0)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Text(signed(adjust), style: text.bodySmall?.copyWith(color: p.soft)),
            ),
          Text(time, style: style?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
        ],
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
      appBar: AppBar(title: Text(t.prayerSettings)),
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
