import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../words.dart';
import 'palette.dart';

/// How far a newer version is. [elsewhere] is what Google Play refuses, such as an app installed another way.
enum UpdateStep { unknown, checking, none, available, downloading, ready, failed, elsewhere }

/// Newer versions from Google Play (Updates.kt). Play downloads in the background and installs only when asked.
class AppUpdates extends ValueNotifier<UpdateStep> {
  AppUpdates() : super(UpdateStep.unknown);
  static const _channel = MethodChannel('sajadah/updates');

  static UpdateStep _of(Object? name) => UpdateStep.values.asNameMap()[name] ?? UpdateStep.unknown;

  Future<UpdateStep> _ask(String method) async {
    try {
      return _of(await _channel.invokeMethod<String>(method));
    } on MissingPluginException {
      return UpdateStep.elsewhere; // iOS, for now
    } on PlatformException catch (e) {
      return e.code == 'elsewhere' ? UpdateStep.elsewhere : UpdateStep.failed;
    }
  }

  /// Looks each time the app opens. Says nothing when that fails: reading without internet is normal.
  Future<void> look() async {
    _channel.setMethodCallHandler((call) async => value = _of(call.arguments));
    if (value == UpdateStep.checking) return;
    final found = await _ask('check');
    if (value != UpdateStep.checking && found != UpdateStep.failed) value = found;
  }

  /// Asked by the reader, so it also says when it did not work.
  Future<void> check() => _run('check');

  /// Google Play asks first, then downloads while the reader goes on.
  Future<void> start() => _run('start');

  Future<void> _run(String method) async {
    if (value == UpdateStep.checking) return;
    value = UpdateStep.checking;
    final found = await _ask(method);
    if (value == UpdateStep.checking) value = found; // Play may have said more meanwhile
  }

  /// Closes the app, installs, and opens it again.
  Future<void> install() async {
    if (await _ask('install') == UpdateStep.failed) value = UpdateStep.failed;
  }

  Future<void> openStore() => _ask('store');
}

final appUpdates = AppUpdates();

/// On the first screen, only while there is a newer version to get or install.
class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: appUpdates,
    builder: (context, step, _) => switch (step) {
      UpdateStep.available || UpdateStep.downloading || UpdateStep.ready => const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: Card(child: UpdateTile()),
      ),
      _ => const SizedBox.shrink(),
    },
  );
}

/// Says how far the newer version is, with the button for the next step.
class UpdateTile extends StatelessWidget {
  const UpdateTile({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: appUpdates,
    builder: (context, step, _) {
      final t = words, p = Palette.of(Theme.of(context).brightness);
      final (String title, String? about, String? button, VoidCallback? press) = switch (step) {
        UpdateStep.unknown => (t.updateCheck, null, null, appUpdates.check),
        UpdateStep.checking => (t.updateChecking, null, null, null),
        UpdateStep.none => (t.updateNone, null, null, appUpdates.check),
        UpdateStep.available => (t.updateAvailable, null, t.updateNow, appUpdates.start),
        UpdateStep.downloading => (t.updateDownloading, t.updateGoOn, null, null),
        UpdateStep.ready => (t.updateReady, t.updateReadyAbout, t.updateInstall, appUpdates.install),
        UpdateStep.failed => (t.updateCheck, t.updateFailed, null, appUpdates.check),
        UpdateStep.elsewhere => (t.updateElsewhere, null, null, appUpdates.openStore),
      };
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Icon(Icons.system_update_outlined, color: button == null ? null : p.brand),
        title: Text(title),
        subtitle: about == null ? null : Text(about),
        trailing: button == null ? null : FilledButton(onPressed: press, child: Text(button)),
        onTap: button == null ? press : null,
      );
    },
  );
}
