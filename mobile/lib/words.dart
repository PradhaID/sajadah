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

  String get menu => id ? 'Menu' : 'Menu';
  String get learn => id ? 'Belajar' : 'Learn';
  String get learnAbout => id
      ? 'Pelajaran dari huruf pertama sampai hukum tajwid, dalam enam level.'
      : 'Lessons from the first letters to the tajweed rules, in six levels.';
  String get guide => id ? 'Panduan Tajwid' : 'Tajweed Guide';
  String get guideAbout => id
      ? 'Semua hukum tajwid yang diberi warna di mushaf ini. Ketuk contoh untuk melihatnya berwarna di halaman.'
      : 'Every tajweed rule coloured in this mushaf. Tap an example to see it coloured on its page.';
  String get signs => id ? 'Tanda Waqaf' : 'Waqf Signs';
  String get signsAbout => id
      ? 'Tanda-tanda yang tercetak di atas teks. Ketuk contoh untuk melihat tandanya di halaman.'
      : 'The signs printed above the text. Tap an example to see the sign on its page.';
  String times(int n) => id ? '$n kali' : '$n times';
  String examples(int n) => id ? '$n ayat' : '$n ayat';
  String get calendar => id ? 'Kalender' : 'Calendar';
  String get about => id ? 'Tentang' : 'About';
  String get aboutText => id
      ? 'Sajadah adalah aplikasi gratis tanpa iklan untuk membaca Al-Quran dan belajar tajwid, dengan halaman, warna, terjemahan, dan pelajaran yang sama dengan situs quran.pradha.id. Setelah unduhan pertama, aplikasi bisa digunakan tanpa internet.'
      : 'Sajadah is a free app without ads for reading the Quran and learning tajweed, with the same pages, colours, translations and lessons as the quran.pradha.id website. After the first download it works without internet.';
  String get aboutData => id
      ? 'Tidak ada akun, iklan, maupun pelacakan. Catatan dan pengaturan Anda hanya disimpan di ponsel ini.'
      : 'No account, ads or tracking. Your notes and settings are stored only on this phone.';
  String get privacy => id ? 'Kebijakan Privasi' : 'Privacy Policy';
  String get terms => id ? 'Syarat & Ketentuan' : 'Terms & Conditions';
  String get contact => id ? 'Kontak' : 'Contact';
  String get opensBrowser => id ? 'Dibuka di browser' : 'Opens in your browser';
  String get cannotOpen => id ? 'Tidak bisa membuka browser.' : 'Could not open the browser.';
  String version(String v) => id ? 'Versi $v' : 'Version $v';
  String get hijriNote => id
      ? 'Tanggal Hijriah mengikuti kalender Umm al-Qura dan bisa berbeda satu hari dari tanggal yang diumumkan di Indonesia.'
      : 'Hijri dates follow the Umm al-Qura calendar and can differ by a day from the dates announced in Indonesia.';
  String get dateNote => id ? 'Catatan untuk hari ini' : 'Note for this day';
  String get today => id ? 'Hari ini' : 'Today';
  String get save => id ? 'Simpan' : 'Save';
  String get close => id ? 'Tutup' : 'Close';
  String get lessonsLoading => id
      ? 'Pelajaran sedang diunduh. Sambungkan ke internet sekali, lalu buka lagi.'
      : 'The lessons are downloading. Connect to the internet once, then open this again.';
  String get rewriting => id
      ? 'Penjelasan pelajaran ini sedang ditulis ulang dan akan diperiksa oleh guru sebelum diterbitkan.'
      : 'The explanation for this lesson is being rewritten and will be checked by a teacher before it is published.';
  String get lessonUnchecked => id
      ? 'Penjelasan ini belum diperiksa oleh ustadz.'
      : 'This explanation has not been checked by a teacher (ustadz) yet.';
  String get adaptedFrom => id ? 'Diadaptasi dari' : 'Adapted from';
  String get adaptedNote => id
      ? 'Diringkas dan diubah kata-katanya; contoh berbahasa Arab dari artikel tidak dipakai. Penjelasan ini memakai lisensi yang sama, CC BY-SA 4.0.'
      : "Shortened and reworded; the articles' Arabic examples are not used. This explanation is under the same licence, CC BY-SA 4.0.";
  String translatedNote(String from) => id
      ? 'Sebagian teks bahasa Indonesia ini diterjemahkan dari artikel bahasa Inggris.'
      : 'Part of this English text is translated from the Indonesian article.';
  String get drillAbout => id
      ? 'Bacalah dari kanan ke kiri. Setiap huruf di sini berharakat fathah, jadi dibaca dengan bunyi a. Bacalah satu per satu dengan suara, lalu cocokkan dengan bacaan di bawahnya.'
      : 'Read from right to left. Every letter here has a fathah, so it is read with an a sound. Read each one aloud, then check the reading below it.';
  String get newLetters => id ? 'Huruf baru' : 'New letters';
  String get readAloud => id ? 'Bacalah' : 'Read aloud';
  String get joinLetters => id ? 'Terpisah, lalu bersambung' : 'Apart, then joined';
  String get inQuran => id ? 'Contoh di Al-Quran' : 'Examples in the Quran';
  String lesson(int n) => id ? 'Pelajaran $n' : 'Lesson $n';
  String rule(String r) => (id ? _rulesId : _rulesEn)[r] ?? r;
  static const _rulesEn = {
    'ghunnah': 'Ghunnah',
    'hamzat_wasl': 'Hamzat wasl',
    'idghaam_ghunnah': 'Idgham with ghunnah',
    'idghaam_mutajanisayn': 'Idgham mutajanisayn',
    'idghaam_mutaqaribayn': 'Idgham mutaqaribayn',
    'idghaam_no_ghunnah': 'Idgham without ghunnah',
    'idghaam_shafawi': 'Idgham shafawi',
    'ikhfa': 'Ikhfa',
    'ikhfa_shafawi': 'Ikhfa shafawi',
    'iqlab': 'Iqlab',
    'lam_shamsiyyah': 'Lam shamsiyyah',
    'madd_2': 'Madd, 2 counts',
    'madd_246': 'Madd, 2, 4 or 6 counts',
    'madd_6': 'Madd, 6 counts',
    'madd_munfasil': 'Madd munfasil',
    'madd_muttasil': 'Madd muttasil',
    'qalqalah': 'Qalqalah',
    'silent': 'Silent letter',
  };
  static const _rulesId = {
    'ghunnah': 'Ghunnah',
    'hamzat_wasl': 'Hamzah washal',
    'idghaam_ghunnah': 'Idgham bighunnah',
    'idghaam_mutajanisayn': 'Idgham mutajanisain',
    'idghaam_mutaqaribayn': 'Idgham mutaqaribain',
    'idghaam_no_ghunnah': 'Idgham bilaghunnah',
    'idghaam_shafawi': 'Idgham syafawi (mimi)',
    'ikhfa': 'Ikhfa',
    'ikhfa_shafawi': 'Ikhfa syafawi',
    'iqlab': 'Iqlab',
    'lam_shamsiyyah': 'Lam syamsiyah',
    'madd_2': 'Mad 2 harakat',
    'madd_246': 'Mad 2, 4 atau 6 harakat',
    'madd_6': 'Mad 6 harakat',
    'madd_munfasil': 'Mad munfashil',
    'madd_muttasil': 'Mad muttashil',
    'qalqalah': 'Qalqalah',
    'silent': 'Huruf yang tidak dibaca',
  };

  List<String> get months => id
      ? const [
          'Januari',
          'Februari',
          'Maret',
          'April',
          'Mei',
          'Juni',
          'Juli',
          'Agustus',
          'September',
          'Oktober',
          'November',
          'Desember',
        ]
      : const [
          'January',
          'February',
          'March',
          'April',
          'May',
          'June',
          'July',
          'August',
          'September',
          'October',
          'November',
          'December',
        ];

  /// Sunday first.
  List<String> get weekdays => id
      ? const ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu']
      : const ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
  List<String> get shortWeekdays => id
      ? const ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab']
      : const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  String fullDate(DateTime d) => id
      ? '${weekdays[d.weekday % 7]}, ${d.day} ${months[d.month - 1]} ${d.year}'
      : '${weekdays[d.weekday % 7]}, ${d.day} ${months[d.month - 1]} ${d.year}';
  String get pageSize => id ? 'Ukuran halaman' : 'Page size';
  String get pageSizeNote => id
      ? 'Halaman memenuhi lebar layar. Saat ponsel diputar, halaman menjadi besar dan bisa digulir ke bawah.'
      : 'Pages fill the width of the screen. With the phone turned sideways, pages are larger and scroll down.';
}
