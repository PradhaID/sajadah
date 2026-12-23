import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../content/core.dart';
import '../content/translation.dart';
import '../prayer/settings.dart';
import '../words.dart';
import 'prayer.dart';
import 'scene.dart';

/// Reader settings. Each change is handed to [onChange], which downloads what it needs.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.values, required this.onChange, this.credits = const [], this.user});
  final Directory? user;
  final Map<String, dynamic> values;
  final List<Credit> credits;
  final Future<bool> Function(String key, Object value) onChange;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool busy = false;

  Future<void> set(String key, Object value) async {
    setState(() => busy = true);
    final ok = await widget.onChange(key, value);
    if (!mounted) return;
    setState(() => busy = false);
    if (!ok) {
      final t = words;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.offline)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = words;
    final v = widget.values, text = Theme.of(context).textTheme;
    final language = appLanguage();
    final translation = v['translation'] as String? ?? standardTranslation(language);
    Widget heading(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Text(s.toUpperCase(), style: text.labelSmall?.copyWith(letterSpacing: .8)),
    );
    // The phone's language first, as on the website.
    final ids = translationNames.keys.toList()
      ..sort(
        (a, b) => (a.startsWith(language == 'id' ? 'indonesian' : 'english') ? 0 : 1).compareTo(
          b.startsWith(language == 'id' ? 'indonesian' : 'english') ? 0 : 1,
        ),
      );
    return Scaffold(
      appBar: AppBar(
        flexibleSpace: const BarArt(),
        title: Text(t.settings),
        bottom: busy ? const PreferredSize(preferredSize: Size.fromHeight(4), child: LinearProgressIndicator()) : null,
      ),
      body: AbsorbPointer(
        absorbing: busy,
        child: ListView(
          children: [
            heading(t.language),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'id', label: Text('🇮🇩 Indonesia')),
                  ButtonSegment(value: 'en', label: Text('🇬🇧 English')),
                ],
                selected: {appLanguage()},
                onSelectionChanged: (s) => set('language', s.first),
              ),
            ),
            heading(t.letters),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'bold', label: Text(t.bold)),
                  ButtonSegment(value: 'light', label: Text(t.light)),
                ],
                selected: {v['weight'] == 'light' ? 'light' : 'bold'},
                onSelectionChanged: (s) => set('weight', s.first),
              ),
            ),
            heading(t.theme),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'auto', label: Text(t.auto)),
                  ButtonSegment(value: 'light', label: Text(t.lightTheme)),
                  ButtonSegment(value: 'dark', label: Text(t.darkTheme)),
                ],
                selected: {v['theme'] as String? ?? 'auto'},
                onSelectionChanged: (s) => set('theme', s.first),
              ),
            ),
            heading(t.pageSize),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 0.7, label: Text('70%')),
                  ButtonSegment(value: 0.85, label: Text('85%')),
                  ButtonSegment(value: 1.0, label: Text('100%')),
                ],
                selected: {
                  switch (v['size']) {
                    0.7 => 0.7,
                    0.85 => 0.85,
                    _ => 1.0,
                  },
                },
                onSelectionChanged: (s) => set('size', s.first),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text(t.pageSizeNote, style: Theme.of(context).textTheme.bodySmall),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: Text(t.tajweedColours),
              subtitle: Text(t.notReviewed),
              value: v['tajweed'] as bool? ?? true,
              onChanged: (on) => set('tajweed', on),
            ),
            if (widget.user != null)
              ListTile(
                title: Text(t.prayerSettings),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PrayerSettingsPage(settings: PrayerSettings.open(widget.user!)),
                  ),
                ),
              ),
            heading(t.translationLabel),
            RadioGroup<String>(
              groupValue: translation,
              onChanged: (id) => id == null ? null : set('translation', id),
              child: Column(
                children: [for (final id in ids) RadioListTile<String>(value: id, title: Text(translationNames[id]!))],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(t.downloadNote, style: text.bodySmall),
            ),
            heading(t.sources),
            for (final c in widget.credits)
              ListTile(dense: true, title: Text('${c.name}, ${c.version}'), subtitle: Text('${c.licence} · ${c.url}')),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
