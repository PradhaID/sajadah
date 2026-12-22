import 'dart:io';

import 'package:crypto/crypto.dart';

import 'manifest.dart';

/// Called while downloading: bytes done and bytes in all.
typedef Progress = void Function(int done, int total);

class SyncError implements Exception {
  SyncError(this.message);
  final String message;
  @override
  String toString() => 'SyncError: $message';
}

/// Content on the phone, laid out as in decision 0008. User data lives in [user], which this class never writes.
class ContentStore {
  ContentStore(this.root, {this.stall = const Duration(seconds: 30)});

  final Directory root;

  /// A download that sends nothing for this long is stopped; what arrived is kept for the next try.
  final Duration stall;

  Directory get _content => Directory('${root.path}/content');
  Directory get packs => Directory('${_content.path}/packs');
  Directory get staging => Directory('${_content.path}/staging');
  File get _current => File('${_content.path}/current.json');
  File get _previous => File('${_content.path}/previous.json');
  Directory get user => Directory('${root.path}/user');

  File file(Pack p) => File('${packs.path}/${p.file}');

  /// The manifest in use, if every one of [needed] is on the phone at its full size. Reads no network.
  Manifest? installed(Iterable<String> needed) {
    if (!_current.existsSync()) return null;
    final Manifest m;
    try {
      m = Manifest.parse(_current.readAsStringSync());
    } on Object {
      return null;
    }
    for (final name in needed) {
      final p = m.pack(name);
      if (p == null || !file(p).existsSync() || file(p).lengthSync() != p.size) return null;
    }
    return m;
  }

  /// Bytes still to download for [needed] from [m].
  int missing(Manifest m, Iterable<String> needed) {
    var n = 0;
    for (final name in needed) {
      final p = m.pack(name);
      if (p != null && !_have(p)) n += p.size;
    }
    return n;
  }

  bool _have(Pack p) => file(p).existsSync() && file(p).lengthSync() == p.size;

  /// Fetches the manifest from [base] (ending in /packs/).
  static Future<Manifest> fetchManifest(Uri base, {HttpClient? client}) async {
    final c = client ?? HttpClient();
    try {
      final res = await (await c.getUrl(base.resolve('manifest.json'))).close();
      if (res.statusCode != 200) throw SyncError('manifest: HTTP ${res.statusCode}');
      return Manifest.parse(await res.transform(const SystemEncoding().decoder).join());
    } finally {
      if (client == null) c.close();
    }
  }

  /// Downloads what [needed] lacks, checks every file, then switches to [m] in one rename.
  /// On any failure the content in use is left as it was.
  Future<void> sync(Uri base, Manifest m, Iterable<String> needed, {Progress? progress, HttpClient? client}) async {
    final wanted = [for (final name in needed) m.pack(name) ?? (throw SyncError('the manifest has no $name pack'))];
    for (final p in wanted) {
      if (p.minApp > appVersion) throw SyncError('${p.name} needs a newer app');
    }
    await packs.create(recursive: true);
    await staging.create(recursive: true);
    final total = wanted.fold(0, (n, p) => n + p.size);
    var done = wanted.where(_have).fold(0, (n, p) => n + p.size);
    progress?.call(done, total);
    final c = client ?? HttpClient();
    try {
      for (final p in wanted.where((p) => !_have(p))) {
        final part = File('${staging.path}/${p.file}.part');
        final before = done;
        await _download(c, base.resolve(p.file), part, p.size, stall, (n) => progress?.call(before + n, total));
        if (await part.length() != p.size || await _hash(part) != p.sha256) {
          await part.delete();
          throw SyncError('${p.file} is damaged');
        }
        await part.rename(file(p).path);
        done = before + p.size;
      }
    } finally {
      if (client == null) c.close();
    }
    // Every file is here and checked. Keep the old manifest until the new content has opened, then switch.
    if (_current.existsSync()) await _current.copy(_previous.path);
    final tmp = File('${_current.path}.tmp');
    await tmp.writeAsString(m.raw, flush: true);
    await tmp.rename(_current.path);
  }

  /// Resumes [part] from its size with a Range request; starts again if the server sends the whole file.
  static Future<void> _download(
    HttpClient c,
    Uri url,
    File part,
    int size,
    Duration stall,
    void Function(int) onBytes,
  ) async {
    var have = part.existsSync() ? part.lengthSync() : 0;
    if (have > size) {
      await part.delete();
      have = 0;
    }
    if (have == size) return;
    final req = await c.getUrl(url);
    if (have > 0) req.headers.set(HttpHeaders.rangeHeader, 'bytes=$have-');
    final res = await req.close().timeout(stall);
    final FileMode mode;
    if (res.statusCode == 206 && have > 0) {
      mode = FileMode.append;
    } else if (res.statusCode == 200) {
      mode = FileMode.write;
      have = 0;
    } else {
      await res.drain<void>();
      throw SyncError('${url.pathSegments.last}: HTTP ${res.statusCode}');
    }
    final sink = part.openWrite(mode: mode);
    try {
      await for (final chunk in res.timeout(stall)) {
        sink.add(chunk);
        have += chunk.length;
        onBytes(have);
      }
    } finally {
      await sink.close();
    }
  }

  static Future<String> _hash(File f) async => (await sha256.bind(f.openRead()).first).toString();

  /// Removes packs that neither the current nor the previous manifest names, and leftover downloads.
  /// Call only after the current content has opened.
  Future<void> clean() async {
    final keep = <String>{};
    for (final f in [_current, _previous]) {
      if (f.existsSync()) {
        try {
          keep.addAll(Manifest.parse(f.readAsStringSync()).packs.map((p) => p.file));
        } on Object {
          // An unreadable old manifest keeps nothing.
        }
      }
    }
    if (packs.existsSync()) {
      for (final f in packs.listSync().whereType<File>()) {
        if (!keep.contains(f.uri.pathSegments.last)) await f.delete();
      }
    }
  }
}
