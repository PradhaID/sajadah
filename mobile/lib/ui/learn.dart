import 'package:material_ui/material_ui.dart';

import '../content/core.dart';
import '../content/lessons.dart';
import '../content/translation.dart';
import '../words.dart';
import 'guide.dart';
import 'scene.dart';

/// The six levels and their lessons, from the shared lessons pack.
class LearnPage extends StatelessWidget {
  const LearnPage({
    super.key,
    required this.lessons,
    required this.core,
    required this.translation,
    required this.colours,
    required this.dark,
    required this.open,
  });
  final Lessons? lessons; // null until the pack is on the phone
  final Core core;
  final Translation translation;
  final List<int> colours, dark;
  final OpenAyah open;

  @override
  Widget build(BuildContext context) {
    final t = words, lang = appLanguage(), text = Theme.of(context).textTheme;
    final l = lessons;
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(t.learn)),
      body: l == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(t.lessonsLoading, textAlign: TextAlign.center),
              ),
            )
          : ListView(
              children: [
                Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: Text(t.learnAbout)),
                for (final v in l.levels) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Text(v.title.pick(lang), style: text.titleMedium),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                    child: Text(v.about.pick(lang), style: text.bodySmall),
                  ),
                  for (final (i, x) in v.lessons.indexed)
                    ListTile(
                      leading: CircleAvatar(radius: 14, child: Text('${i + 1}', style: text.labelMedium)),
                      title: Text(x.title.pick(lang)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => LessonPage(
                            level: v,
                            number: i + 1,
                            lesson: x,
                            core: core,
                            translation: translation,
                            colours: colours,
                            dark: dark,
                            open: open,
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

class LessonPage extends StatelessWidget {
  const LessonPage({
    super.key,
    required this.level,
    required this.number,
    required this.lesson,
    required this.core,
    required this.translation,
    required this.colours,
    required this.dark,
    required this.open,
  });
  final Level level;
  final int number;
  final Lesson lesson;
  final Core core;
  final Translation translation;
  final List<int> colours, dark;
  final OpenAyah open;

  @override
  Widget build(BuildContext context) {
    final t = words, lang = appLanguage(), theme = Theme.of(context), text = theme.textTheme;
    final soft = text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final x = lesson;
    final paragraphs = [
      for (final p in x.paragraphs)
        for (final part in p.pick(lang).split('\n\n'))
          if (part.trim().isNotEmpty) part.trim(),
    ];
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(x.title.pick(lang))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text('${level.title.pick(lang)} · ${t.lesson(number)}', style: soft),
          const SizedBox(height: 12),
          if (paragraphs.isNotEmpty) ...[
            for (final p in paragraphs)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(p, style: text.bodyLarge),
              ),
            Text(t.lessonUnchecked, style: soft),
          ] else if (x.drills.isNotEmpty)
            Text(t.drillAbout, style: text.bodyLarge)
          else
            Text(t.rewriting, style: soft),
          for (final d in x.drills) ...[
            const SizedBox(height: 20),
            Text(
              d.kind == 'new' ? t.newLetters : (d.kind == 'apart' ? t.joinLetters : t.readAloud),
              style: text.titleMedium,
            ),
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.rtl,
              child: LayoutBuilder(
                builder: (context, box) {
                  final across = box.maxWidth > 560 ? 5 : 3, w = (box.maxWidth - 8 * (across - 1)) / across;
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [for (final s in d.items) SizedBox(width: w, child: _DrillCard(s, lang))],
                  );
                },
              ),
            ),
          ],
          if (x.rules.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(t.inQuran, style: text.titleMedium),
            for (final r in x.rules)
              if (core.rules.contains(r))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: swatch(context, colours, dark, core.rules.indexOf(r)),
                  title: Text(t.rule(r)),
                  subtitle: Text(t.examples(core.ruleAyat[core.rules.indexOf(r)].length)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => AyahList(
                        title: t.rule(r),
                        ayat: core.ruleAyat[core.rules.indexOf(r)],
                        core: core,
                        translation: translation,
                        open: open,
                        lead: swatch(context, colours, dark, core.rules.indexOf(r)),
                      ),
                    ),
                  ),
                ),
          ],
          if (x.signs) ...[
            const SizedBox(height: 20),
            Text(t.signs, style: text.titleMedium),
            ...signTiles(context, core, translation, open),
          ],
          if (x.credits.isNotEmpty) ...[
            const Divider(height: 32),
            Text(t.adaptedFrom, style: text.labelLarge),
            for (final c in x.credits) Text('${c.name}, ${c.version}, ${c.licence}\n${c.url}', style: soft),
            const SizedBox(height: 6),
            Text(t.adaptedNote, style: soft),
            if (x.translated == lang) Text(t.translatedNote(x.translated), style: soft),
          ],
        ],
      ),
    );
  }
}

/// One drill item: letters with fathah in the Madina font (letters, never Quran text), its reading under it.
class _DrillCard extends StatelessWidget {
  const _DrillCard(this.s, this.lang);
  final Spoken s;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          if (s.apart.isNotEmpty)
            Text(
              s.apart,
              style: TextStyle(
                fontFamily: 'Madina',
                fontSize: 20,
                height: 1.8,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          Text(
            s.text,
            style: TextStyle(fontFamily: 'Madina', fontSize: 38, height: 2.1, color: theme.colorScheme.onSurface),
          ),
          Text(
            s.say.pick(lang),
            textDirection: TextDirection.ltr,
            style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
          ),
          if (s.name != null)
            Text(s.name!.pick(lang), textDirection: TextDirection.ltr, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}
