import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../words.dart';
import 'scene.dart';

/// Notes by day ("2026-12-22"), in the same form as the website's quran_date_marks, kept in the user folder.
class DateMarks {
  DateMarks(this.file, this.values);
  final File file;
  final Map<String, String> values;

  static DateMarks open(Directory user) {
    final f = File('${user.path}/date_marks.json');
    try {
      return DateMarks(f, (jsonDecode(f.readAsStringSync()) as Map<String, dynamic>).cast<String, String>());
    } on Object {
      return DateMarks(f, {});
    }
  }

  void set(String key, String text) {
    if (text.trim().isEmpty) {
      values.remove(key);
    } else {
      values[key] = text.trim();
    }
    file.parent.createSync(recursive: true);
    final tmp = File('${file.path}.tmp')..writeAsStringSync(jsonEncode(values), flush: true);
    tmp.renameSync(file.path);
  }
}

const _hijri = MethodChannel('sajadah/hijri');

/// A month's Hijri days from the phone's Umm al-Qura calendar, or null where the phone has none.
Future<({List<int> days, List<int> months, List<String> labels, String title})?> hijriMonth(
  int year,
  int month,
  String lang,
) async {
  try {
    final r = await _hijri.invokeMapMethod<String, Object?>('month', {'year': year, 'month': month, 'lang': lang});
    if (r == null) return null;
    return (
      days: (r['days'] as List).cast<int>(),
      months: (r['months'] as List).cast<int>(),
      labels: (r['labels'] as List).cast<String>(),
      title: r['title'] as String,
    );
  } on Object {
    return null;
  }
}

/// Western digits written as Arabic-Indic ones (٠–٩), for Hijri day numbers.
String arabicDigits(int n) => String.fromCharCodes(n.toString().codeUnits.map((c) => c - 0x30 + 0x0660));

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, required this.user});
  final Directory user;
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late final marks = DateMarks.open(widget.user);
  final now = DateTime.now();
  late int year = now.year, month = now.month;
  ({List<int> days, List<int> months, List<String> labels, String title})? hijri;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final h = await hijriMonth(year, month, appLanguage());
    if (mounted) setState(() => hijri = h);
  }

  void move(int step) {
    setState(() {
      final d = DateTime(year, month + step);
      year = d.year;
      month = d.month;
      hijri = null;
    });
    _load();
  }

  String keyOf(int d) => '$year-${month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';

  Future<void> openDay(int d) async {
    final t = words;
    final key = keyOf(d);
    final field = TextEditingController(text: marks.values[key] ?? '');
    final label = t.fullDate(DateTime(year, month, d));
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label, style: Theme.of(context).textTheme.titleLarge),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hijri != null && d <= hijri!.labels.length) Text(hijri!.labels[d - 1]),
            const Divider(height: 24),
            Text(t.dateNote.toUpperCase(), style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 0.8)),
            const SizedBox(height: 8),
            TextField(
              controller: field,
              maxLines: 4,
              autofocus: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.close)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t.save)),
        ],
      ),
    );
    if (saved == true) setState(() => marks.set(key, field.text));
  }

  @override
  Widget build(BuildContext context) {
    final t = words, theme = Theme.of(context), text = theme.textTheme;
    final first = DateTime(year, month), count = DateTime(year, month + 1, 0).day;
    final blank = first.weekday % 7; // Sunday first, as on the website
    final days = t.shortWeekdays;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(t.calendar)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(t.hijriNote, style: text.bodySmall),
          const SizedBox(height: 16),
          Row(
            children: [
              IconButton.outlined(onPressed: () => move(-1), icon: const Icon(Icons.chevron_left)),
              Expanded(
                child: Column(
                  children: [
                    Text('${t.months[month - 1]} $year', style: text.titleMedium),
                    Text(hijri?.title ?? '', style: text.bodySmall, textAlign: TextAlign.center),
                  ],
                ),
              ),
              IconButton.outlined(onPressed: () => move(1), icon: const Icon(Icons.chevron_right)),
            ],
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 0.8,
            children: [
              for (final d in days) Center(child: Text(d, style: text.labelSmall)),
              for (var i = 0; i < blank; i++) const SizedBox(),
              for (var d = 1; d <= count; d++)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => openDay(d),
                  child: Ink(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: year == now.year && month == now.month && d == now.day
                          ? theme.colorScheme.primaryContainer
                          : null,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('$d', style: text.titleSmall),
                          if (hijri != null && d <= hijri!.days.length)
                            Text(arabicDigits(hijri!.days[d - 1]), style: text.bodySmall),
                          if (marks.values.containsKey(keyOf(d)))
                            Container(
                              width: 5,
                              height: 5,
                              margin: const EdgeInsets.only(top: 2),
                              decoration: BoxDecoration(color: theme.colorScheme.primary, shape: BoxShape.circle),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: OutlinedButton(
              onPressed: () {
                setState(() {
                  year = now.year;
                  month = now.month;
                });
                _load();
              },
              child: Text(t.today),
            ),
          ),
        ],
      ),
    );
  }
}
