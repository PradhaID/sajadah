import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../words.dart';
import 'scene.dart';
import 'updates.dart';

const _system = MethodChannel('sajadah/system');

/// The website's page for [path] in the app's language, e.g. /privacy or /id/privacy.
String sitePage(String path) => 'https://quran.pradha.id${appLanguage() == 'id' ? '/id' : ''}$path';

/// Opens one of our web pages in the phone's browser. The app never shows web pages itself.
Future<void> openSite(BuildContext context, String path) async {
  bool ok;
  try {
    ok = await _system.invokeMethod<bool>('open', {'url': sitePage(path)}) ?? false;
  } on PlatformException {
    ok = false;
  }
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(words.cannotOpen)));
  }
}

/// Opens the phone's share menu with [text]. False when the phone has none.
Future<bool> shareText(String text) async {
  try {
    return await _system.invokeMethod<bool>('share', {'text': text}) ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false; // iOS, for now
  }
}

/// What the app is, its version, and links to the privacy policy, terms and contact pages on the website.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  Future<String?> _version() async {
    try {
      return await _system.invokeMethod<String>('version');
    } on PlatformException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = words;
    final text = Theme.of(context).textTheme;
    ListTile link(IconData icon, String title, String path) => ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(t.opensBrowser),
      trailing: const Icon(Icons.open_in_new, size: 18),
      onTap: () => openSite(context, path),
    );
    return Scaffold(
      appBar: AppBar(flexibleSpace: const BarArt(), title: Text(t.about)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset('assets/icon.png', width: 64, height: 64),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.title, style: text.headlineSmall),
                      FutureBuilder<String?>(
                        future: _version(),
                        builder: (context, v) => Text(v.data == null ? '' : t.version(v.data!), style: text.bodyMedium),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(t.aboutText, style: text.bodyLarge),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(t.aboutData, style: text.bodyMedium),
          ),
          const Divider(indent: 16, endIndent: 16),
          const UpdateTile(),
          link(Icons.privacy_tip_outlined, t.privacy, '/privacy'),
          link(Icons.gavel_outlined, t.terms, '/terms'),
          link(Icons.mail_outline, t.contact, '/contact'),
          link(Icons.menu_book_outlined, t.sources, '/about#sources'),
        ],
      ),
    );
  }
}
