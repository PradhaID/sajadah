import 'dart:ui';

import 'package:flutter/foundation.dart';

/// The language chosen in the app: 'id', 'en', or null to follow the phone.
final languageChoice = ValueNotifier<String?>(null);

/// The language in use: the chosen one, or the phone's when it is Indonesian, else English.
String appLanguage() => languageChoice.value ?? (PlatformDispatcher.instance.locale.languageCode == 'id' ? 'id' : 'en');

/// The app's words in the language in use.
Words get words => Words._(appLanguage() == 'id');

/// User-facing text in Indonesian and English.
class Words {
  const Words._(this.id);
  factory Words.of(Locale l) => Words._(l.languageCode == 'id');
  final bool id;

  String get title => 'Sajadah';
  String get firstRun => id
      ? 'Unduh isi Al-Quran sekali, lalu baca tanpa internet.'
      : 'Download the Quran once, then read without internet.';
  String download(String size) => id ? 'Unduh ($size)' : 'Download ($size)';
  String get downloading => id ? 'Mengunduh…' : 'Downloading…';
  String get offline => id
      ? 'Tidak bisa terhubung. Periksa internet lalu coba lagi.'
      : 'Could not connect. Check the internet and try again.';
  String get damaged => id ? 'Unduhan rusak. Coba lagi.' : 'The download was damaged. Try again.';
  String get retry => id ? 'Coba lagi' : 'Try again';
  String page(int n, int of) => id ? 'Halaman $n dari $of' : 'Page $n of $of';
  String get notReviewed =>
      id ? 'Warna tajwid belum diperiksa oleh ustadz.' : 'Tajweed colours have not been checked by a teacher yet.';
  String ayahOf(int a, int of) => id ? 'Ayat $a dari $of' : 'Ayah $a of $of';
  String get note => id ? 'Catatan Anda' : 'Your note';
  String get noteHint => id ? 'Tulis catatan untuk ayat ini' : 'Write a note for this ayah';
  String get contents => id ? 'Daftar isi' : 'Contents';
  String get surah => 'Surah';
  String get search => id ? 'Cari' : 'Search';
  String get bookmarks => id ? 'Penanda' : 'Bookmarks';
  String get notes => id ? 'Catatan' : 'Notes';
  String get searchHint => id ? 'Kata, surah, atau 2:255' : 'Word, surah, or 2:255';
  String found(int n) => id ? '$n ayat ditemukan' : '$n ayat found';
  String get noBookmarks => id
      ? 'Belum ada penanda. Ketuk ayat lalu ikon penanda.'
      : 'No bookmarks yet. Tap an ayah, then the bookmark icon.';
  String get noNotes => id ? 'Belum ada catatan. Ketuk ayat untuk menulis.' : 'No notes yet. Tap an ayah to write one.';
  String get bookmark => id ? 'Tandai ayat' : 'Bookmark ayah';
  String juz(int n) => 'Juz $n';
  String ayat(int n) => '$n ${id ? 'ayat' : 'ayat'}';
  String get settings => id ? 'Pengaturan' : 'Settings';
  String get letters => id ? 'Huruf' : 'Letters';
  String get bold => id ? 'Tebal' : 'Bold';
  String get light => id ? 'Tipis' : 'Light';
  String get theme => id ? 'Tema' : 'Theme';
  String get auto => id ? 'Otomatis' : 'Auto';
  String get lightTheme => id ? 'Terang' : 'Light';
  String get darkTheme => id ? 'Gelap' : 'Dark';
  String get tajweedColours => id ? 'Warna tajwid' : 'Tajweed colours';
  String get translationLabel => id ? 'Terjemahan' : 'Translation';
  String get downloadNote => id
      ? 'Huruf atau terjemahan lain diunduh sekali (sekitar 0,3–3 MB), lalu bisa dipakai tanpa internet.'
      : 'Other letters or translations download once (about 0.3–3 MB), then work without internet.';
  String get language => id ? 'Bahasa' : 'Language';
  String get switchLanguage => id ? 'Switch to English' : 'Ganti ke Bahasa Indonesia';
  String get writing => id ? 'Belajar menulis huruf' : 'Learn to write letters';
  String get traceHint => id ? 'Tebalkan huruf dengan jarimu' : 'Trace the letter with your finger';
  String get wellDone => id ? 'Hebat! Kamu dapat bintang' : 'Well done! You got a star';
  String get stayInside => id ? 'Tetap di dalam huruf, lalu ulangi' : 'Stay inside the letter, then try again';
  String get previous => id ? 'Sebelumnya' : 'Previous';
  String get again => id ? 'Ulangi' : 'Try again';
  String get next => id ? 'Berikutnya' : 'Next';
  String get sources => id ? 'Sumber dan lisensi' : 'Sources and licences';
  String get credit => 'Tanzil Uthmani 1.1 · tanzil.net';
}
