import 'dart:convert';

/// The pack format and app version this build understands. A manifest or pack asking for more is refused.
const supportedFormat = 1;
const appVersion = 1;

/// One downloadable pack, as listed in manifest.json.
class Pack {
  Pack({required this.name, required this.file, required this.size, required this.sha256, required this.minApp});

  factory Pack.fromJson(Map<String, dynamic> j) => Pack(
    name: j['name'] as String,
    file: j['file'] as String,
    size: j['size'] as int,
    sha256: j['sha256'] as String,
    minApp: j['min_app'] as int,
  );

  final String name, file, sha256;
  final int size, minApp;
}

/// The list of packs of one content version.
class Manifest {
  Manifest(this.format, this.version, this.packs, this.raw);

  /// Reads a manifest and refuses one this app cannot use. File names must be plain names, never paths.
  factory Manifest.parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final format = j['format'] as int;
    if (format > supportedFormat) throw const FormatException('content needs a newer app');
    final packs = [for (final p in j['packs'] as List) Pack.fromJson(p as Map<String, dynamic>)];
    for (final p in packs) {
      if (!RegExp(r'^[a-z0-9_.-]+$').hasMatch(p.file) || p.file.startsWith('.')) {
        throw FormatException('bad file name ${p.file}');
      }
    }
    return Manifest(format, j['version'] as String, packs, raw);
  }

  final int format;
  final String version;
  final List<Pack> packs;
  final String raw;

  Pack? pack(String name) {
    for (final p in packs) {
      if (p.name == name) return p;
    }
    return null;
  }
}
