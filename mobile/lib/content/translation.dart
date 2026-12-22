import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

/// A translation pack from QuranEnc, shown exactly as published, with its source and version.
class Translation {
  Translation._(this.id, this.language, this.name, this.version, this.url, this.ayat, this.notes);

  factory Translation.parse(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    if (j['format'] != 1) throw const FormatException('unknown translation format');
    final ayat = (j['ayat'] as List).cast<String>(), notes = (j['notes'] as List).cast<String>();
    if (ayat.length != 6236 || notes.length != 6236) throw const FormatException('the translation is incomplete');
    return Translation._(
      j['id'] as String,
      j['language'] as String,
      j['name'] as String,
      j['version'] as String,
      j['url'] as String,
      ayat,
      notes,
    );
  }

  static Future<Translation> open(String path) =>
      Isolate.run(() => Translation.parse(utf8.decode(gzip.decode(File(path).readAsBytesSync()))));

  final String id, language, name, version, url;
  final List<String> ayat, notes; // by ayah index, as in the core pack

  /// The credit shown under the text: name, version and source.
  String get credit => '$name, $version · QuranEnc.com';
}

/// The standard translation for a language: the first of that language in content/sources.json.
String standardTranslation(String language) => language == 'id' ? 'indonesian_affairs' : 'english_saheeh';

/// Names of the translations the website offers, as in content/sources.json, shown before one is downloaded.
const translationNames = {
  'indonesian_affairs': 'Indonesian Translation - Ministry of Religious Affairs',
  'indonesian_complex': 'Indonesian Translation - The Complex',
  'english_saheeh': 'English Translation - Saheeh International',
  'english_rwwad': 'English Translation - Rowwad Translation Center',
  'english_hilali_khan': 'English Translation - Hilali and Khan',
};
