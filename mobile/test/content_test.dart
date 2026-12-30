import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sajadah/content/core.dart';
import 'package:sajadah/content/manifest.dart';
import 'package:sajadah/content/pages.dart';
import 'package:sajadah/content/store.dart';
import 'package:sajadah/main.dart';
import 'package:sajadah/words.dart';

// These tests read the real packs in ../build/content (run `go run ./cmd/build-content` first).
final built = Directory('../build/content');
Manifest builtManifest() => Manifest.parse(File('${built.path}/manifest.json').readAsStringSync());
String builtFile(String name) => '${built.path}/${builtManifest().pack(name)!.file}';

/// Serves the built packs as the website does, with Range. [fault] can cut a body short or flip one byte.
class PackServer {
  late HttpServer server;
  String manifest = File('${built.path}/manifest.json').readAsStringSync();
  String fault = ''; // '', 'cut' or 'flip'
  final ranges = <String>[];

  Uri get base => Uri.parse('http://127.0.0.1:${server.port}/packs/');

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final name = req.uri.pathSegments.last;
      final res = req.response;
      if (name == 'manifest.json') {
        res.write(manifest);
        return res.close();
      }
      final listed = Manifest.parse(manifest).packs.any((p) => p.file == name);
      if (!listed) {
        res.statusCode = 404;
        return res.close();
      }
      var bytes = File('${built.path}/$name').readAsBytesSync();
      final range = req.headers.value(HttpHeaders.rangeHeader);
      ranges.add(range ?? '');
      var from = 0;
      if (range != null) {
        from = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
        res.statusCode = 206;
      }
      if (fault == 'flip') {
        bytes = Uint8List.fromList(bytes);
        bytes[bytes.length ~/ 2] ^= 0xff;
      }
      final body = bytes.sublist(from);
      res.contentLength = body.length;
      if (fault == 'cut') {
        res.add(body.sublist(0, body.length ~/ 2));
        await res.flush(); // and then nothing more, like a phone losing its signal
        return;
      }
      res.add(body);
      await res.close();
    });
  }
}

void main() {
  test('every drawn word belongs to the same ayah as on the website', () async {
    final core = await Core.open(builtFile('core'));
    final fixture = jsonDecode(File('test/fixtures/line_ayat.json').readAsStringSync()) as Map<String, dynamic>;
    for (final weight in ['bold', 'light']) {
      final pages = await PageFile.open(builtFile('pages-$weight'));
      expect(pages.pageCount, 604);
      final want = fixture[weight] as Map<String, dynamic>;
      for (final MapEntry(key: page, value: lines) in want.entries) {
        final drawn = pages.page(int.parse(page));
        final got = [
          for (var n = 0; n < drawn.length; n++)
            core.lineAyat(core.lines[int.parse(page) - 1][n], drawn[n].words.length),
        ];
        expect(got, lines, reason: '$weight page $page');
      }
    }
  });

  test('every glyph used on every page has an outline', () async {
    for (final weight in ['bold', 'light']) {
      final pages = await PageFile.open(builtFile('pages-$weight'));
      for (var n = 1; n <= 604; n++) {
        for (final line in pages.page(n)) {
          for (final w in line.words) {
            for (var i = 0; i < w.length; i += 4) {
              expect(pages.outlines.containsKey(w[i]), isTrue, reason: '$weight page $n glyph ${w[i]}');
            }
          }
        }
      }
    }
  });

  test('core counts match the Quran: 114 surahs, 6,236 ayat, 604 pages', () async {
    final core = await Core.open(builtFile('core'));
    expect(core.surahs.length, 114);
    expect(core.ayat.length, 6236);
    expect(core.lines.length, 604);
  });

  test('a manifest asking for a newer app is refused', () {
    expect(() => Manifest.parse('{"format":2,"version":"x","packs":[]}'), throwsFormatException);
    expect(
      () => Manifest.parse(
        '{"format":1,"version":"x","packs":[{"name":"core","file":"../x","size":1,"sha256":"","min_app":1}]}',
      ),
      throwsFormatException,
    );
  });

  group('sync', () {
    late PackServer srv;
    late Directory root;
    late ContentStore store;
    late File note;
    setUp(() async {
      srv = PackServer();
      await srv.start();
      root = await Directory.systemTemp.createTemp('sajadah');
      store = ContentStore(root, stall: const Duration(seconds: 1));
      await store.user.create(recursive: true);
      note = File('${store.user.path}/notes.json')..writeAsStringSync('{"2:255":"keep me"}');
    });
    tearDown(() async {
      await srv.server.close(force: true);
      await root.delete(recursive: true);
    });

    test('downloads, checks and switches; works with no network afterwards', () async {
      final m = await ContentStore.fetchManifest(srv.base);
      expect(store.installed(['core']), isNull);
      await store.sync(srv.base, m, ['core']);
      await srv.server.close(force: true); // airplane mode
      final now = store.installed(['core'])!;
      expect(now.version, m.version);
      expect((await Core.open(store.file(now.pack('core')!).path)).ayat.length, 6236);
      expect(note.readAsStringSync(), '{"2:255":"keep me"}');
    });

    test('a changed phone language, offline, keeps the translation that is on the phone', () async {
      final settings = Settings.open(store.user);
      languageChoice.value = 'id';
      addTearDown(() => languageChoice.value = null);
      expect(spareTranslation(store, settings), isNull); // nothing here yet: the first download
      await store.sync(srv.base, await ContentStore.fetchManifest(srv.base), packsFor(settings));
      expect(spareTranslation(store, settings), isNull);
      languageChoice.value = 'en';
      final spare = spareTranslation(store, settings);
      expect(spare, 'indonesian_affairs');
      expect(store.installed(packsFor(settings, translation: spare)), isNotNull);
    });

    test('an interrupted download resumes where it stopped', () async {
      final m = await ContentStore.fetchManifest(srv.base);
      srv.fault = 'cut';
      await expectLater(store.sync(srv.base, m, ['core']), throwsA(anything));
      expect(store.installed(['core']), isNull);
      srv.fault = '';
      await store.sync(srv.base, m, ['core']);
      expect(srv.ranges.last, startsWith('bytes='));
      expect(store.installed(['core']), isNotNull);
    });

    test('a damaged pack is refused and the content in use stays', () async {
      final m = await ContentStore.fetchManifest(srv.base);
      await store.sync(srv.base, m, ['core']);
      // A new version with a damaged page pack.
      srv.manifest = srv.manifest.replaceFirst('"version": "${m.version}"', '"version": "next"');
      final next = await ContentStore.fetchManifest(srv.base);
      expect(next.version, 'next');
      srv.fault = 'flip';
      await expectLater(store.sync(srv.base, next, ['core', 'pages-bold']), throwsA(isA<SyncError>()));
      expect(store.installed(['core'])!.version, m.version);
      expect(store.staging.listSync(), isEmpty);
      expect(note.readAsStringSync(), '{"2:255":"keep me"}');
    });

    test('an update keeps notes and removes only unused packs after it opens', () async {
      final m = await ContentStore.fetchManifest(srv.base);
      await store.sync(srv.base, m, ['core']);
      srv.manifest = srv.manifest.replaceFirst('"version": "${m.version}"', '"version": "next"');
      final next = await ContentStore.fetchManifest(srv.base);
      File('${store.packs.path}/old-unused.json.gz').writeAsStringSync('x');
      await store.sync(srv.base, next, ['core', 'pages-bold']);
      expect(store.installed(['core', 'pages-bold'])!.version, 'next');
      await store.clean();
      expect(File('${store.packs.path}/old-unused.json.gz').existsSync(), isFalse);
      expect(store.installed(['core', 'pages-bold']), isNotNull);
      expect(note.readAsStringSync(), '{"2:255":"keep me"}');
    });
  });
}
