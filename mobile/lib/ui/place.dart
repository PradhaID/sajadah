import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../prayer/alerts.dart';
import '../prayer/settings.dart';
import '../words.dart';

const _place = MethodChannel('sajadah/place');

/// Finding where the reader is, for the screens that need it (prayer times and the qibla).
mixin PlaceFinder<T extends StatefulWidget> on State<T> {
  PrayerSettings get settings;
  bool locating = false;
  String? problem;

  /// On opening: looks again without asking for anything, if the reader allowed it before.
  Future<void> refreshPlace() async {
    try {
      if (settings.position != null && await _place.invokeMethod<bool>('allowed') == true) await locate(quiet: true);
    } on Object {
      // The last place stays.
    }
  }

  Future<void> locate({bool quiet = false}) async {
    if (locating || !mounted) return;
    setState(() {
      locating = true;
      problem = null;
    });
    try {
      final r = (await _place.invokeMapMethod<String, double>('locate'))!;
      final needsName = settings.setPosition(r['lat']!, r['lng']!);
      unawaited(saveAlerts(settings));
      if (mounted) setState(() => locating = false);
      if (needsName) await _name();
    } on Object catch (e) {
      if (!mounted) return;
      final t = words;
      setState(() {
        locating = false;
        if (!quiet) {
          problem = switch (e is PlatformException ? e.code : '') {
            'denied' => t.locationDenied,
            'off' => t.locationOff,
            _ => t.locationFailed,
          };
        }
      });
    }
  }

  /// The district or city, not the village, which an approximate position can get wrong; without internet the coordinates stay, and the next opening tries again.
  Future<void> _name() async {
    final at = settings.position!, language = appLanguage();
    final r = await _place.invokeMapMethod<String, String?>('name', {'lat': at.lat, 'lng': at.lng, 'lang': language});
    if (r == null) return;
    final names = <String>[];
    for (final k in ['district', 'city', 'province']) {
      final n = r[k];
      if (n != null && !names.contains(n)) names.add(n);
    }
    if (names.isEmpty) return;
    settings.setPlace(at, names, r['country'], language);
    unawaited(saveAlerts(settings)); // the country can decide the method
    if (mounted) setState(() {});
  }

  /// Before the first position: why it is needed, and the button that asks for it.
  Widget askPlace(BuildContext context) {
    final t = words;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            const Icon(Icons.location_on_outlined, size: 48),
            const SizedBox(height: 16),
            Text(t.locationWhy, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: locating ? null : locate,
              icon: const Icon(Icons.my_location),
              label: Text(locating ? t.locating : t.useLocation),
            ),
            if (problem != null) ...[
              const SizedBox(height: 16),
              Text(
                problem!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
