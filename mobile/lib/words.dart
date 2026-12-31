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
  String get copyAyah => id ? 'Salin ayat' : 'Copy ayah';
  String get copied => id ? 'Tersalin' : 'Copied';
  String get shareAyah => id ? 'Bagikan ayat' : 'Share ayah';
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

  String get writingShort => id ? 'Menulis' : 'Writing';
  String get home => id ? 'Beranda' : 'Home';
  String get quran => 'Quran';
  String get compass => id ? 'Kiblat' : 'Qibla';
  String get nextPrayer => id ? 'Salat berikutnya' : 'Next prayer';
  String get explore => id ? 'Baca & jelajahi' : 'Read & explore';
  String get pageShort => id ? 'Hal.' : 'Page';
  String get juzTab => 'Juz';
  String get bySurah => id ? 'Pilih dari 114 surah' : 'Browse 114 surahs';
  String get byJuz => id ? 'Pilih dari 30 juz' : 'Browse 30 juz';
  String get lastRead => id ? 'Terakhir dibaca' : 'Last read';
  String get continueReading => id ? 'Lanjutkan membaca' : 'Continue reading';
  String get setPlace => id ? 'Atur lokasi untuk jadwal salat' : 'Set your location for prayer times';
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
      ? 'Warna seperti lampu lalu lintas: merah berhenti, hijau lanjut. Ketuk tanda untuk melihat ayat yang memakainya.'
      : 'Colours as in a traffic light: red to stop, green to continue. Tap a sign to see the ayat that have it.';
  String get signsNote => id
      ? 'Penjelasan ini belum diperiksa oleh ustadz. Halaman mushaf tidak memakai warna ini.'
      : 'No ustadz has checked these explanations yet. The mushaf pages do not use these colours.';
  String times(int n) => id ? '$n kali' : '$n times';
  String examples(int n) => id ? '$n ayat' : '$n ayat';
  String get calendar => id ? 'Kalender' : 'Calendar';
  String get about => id ? 'Tentang' : 'About';
  String get aboutText => id
      ? 'Sajadah adalah aplikasi gratis tanpa iklan untuk membaca Al-Quran dan belajar tajwid, dengan halaman, warna, terjemahan, dan pelajaran yang sama dengan situs quran.pradha.id. Setelah unduhan pertama, aplikasi bisa digunakan tanpa internet.'
      : 'Sajadah is a free app without ads for reading the Quran and learning tajweed, with the same pages, colours, translations and lessons as the quran.pradha.id website. After the first download it works without internet.';
  String get aboutData => id
      ? 'Tidak ada akun, iklan, maupun pelacakan. Catatan, pengaturan, dan tempat Anda hanya disimpan di ponsel ini.'
      : 'No account, ads or tracking. Your notes, settings and place are stored only on this phone.';
  String get privacy => id ? 'Kebijakan Privasi' : 'Privacy Policy';
  String get terms => id ? 'Syarat & Ketentuan' : 'Terms & Conditions';
  String get contact => id ? 'Kontak' : 'Contact';
  String get opensBrowser => id ? 'Dibuka di browser' : 'Opens in your browser';
  String get cannotOpen => id ? 'Tidak bisa membuka browser.' : 'Could not open the browser.';
  String version(String v) => id ? 'Versi $v' : 'Version $v';
  String get updateCheck => id ? 'Periksa pembaruan' : 'Check for updates';
  String get updateChecking => id ? 'Memeriksa…' : 'Checking…';
  String get updateNone => id ? 'Ini sudah versi terbaru' : 'This is the newest version';
  String get updateAvailable => id ? 'Versi baru tersedia' : 'A new version is available';
  String get updateNow => id ? 'Perbarui' : 'Update';
  String get updateDownloading => id ? 'Mengunduh versi baru' : 'Downloading the new version';
  String get updateGoOn => id ? 'Anda bisa terus membaca.' : 'You can go on reading.';
  String get updateReady => id ? 'Versi baru siap dipasang' : 'The new version is ready';
  String get updateReadyAbout => id
      ? 'Aplikasi ditutup dan dibuka lagi sebentar. Catatan Anda tetap ada.'
      : 'The app closes and opens again for a moment. Your notes stay.';
  String get updateInstall => id ? 'Pasang' : 'Install';
  String get updateFailed => id
      ? 'Google Play belum bisa ditanya. Periksa internet, lalu coba lagi.'
      : 'Could not ask Google Play. Check your internet, then try again.';
  String get updateElsewhere => id ? 'Lihat versi terbaru di Google Play' : 'See the newest version on Google Play';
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
  String get khatam => id ? 'Rencana Khatam' : 'Khatam Plan';
  String get khatamShort => id ? 'Khatam pada tanggal pilihan Anda' : 'Finish the Quran by a date you choose';
  String get khatamAbout => id
      ? 'Pilih tanggal khatam. Sajadah menghitung halaman untuk setiap hari. Jika ada hari yang terlewat, sisanya dibagi lagi.'
      : 'Choose a date to finish the Quran. Sajadah works out the pages for each day. If you miss a day, the rest is shared out again.';
  String get khatamDone =>
      id ? 'Alhamdulillah, Anda sudah khatam.' : 'Alhamdulillah, you have finished reading the Quran.';
  String get finishOn => id ? 'Tanggal khatam' : 'Finish on';
  String days(int n) => id ? '$n hari' : '$n days';
  String get dayEarlier => id ? 'Satu hari lebih awal' : 'One day earlier';
  String get dayLater => id ? 'Satu hari lebih lambat' : 'One day later';
  String get beginAt => id ? 'Mulai dari' : 'Start from';
  String pageN(int n) => id ? 'Halaman $n' : 'Page $n';
  String perDay(int n) => id ? '$n halaman sehari' : (n == 1 ? '1 page a day' : '$n pages a day');
  String perPrayer(int n) => id
      ? 'Sekitar $n halaman setelah setiap salat wajib'
      : 'About $n ${n == 1 ? 'page' : 'pages'} after each of the five prayers';
  String get startPlan => id ? 'Mulai rencana' : 'Start the plan';
  String get newPlan => id ? 'Buat rencana baru' : 'Make a new plan';
  String get notYet => id ? 'Belum selesai' : 'Not finished yet';
  String pagesLeft(int n) => id ? '$n halaman lagi hari ini' : '$n ${n == 1 ? 'page' : 'pages'} left today';
  String get todayRead => id ? 'Bacaan hari ini selesai' : 'Today’s pages are read';
  String readTo(int page) => id ? 'Baca sampai halaman $page' : 'Read to page $page';
  String readFrom(int page) => id ? 'Baca dari halaman $page' : 'Read from page $page';
  String pagesRead(int n, int of) => id ? 'Sampai halaman $n dari $of' : 'Up to page $n of $of';
  String daysLeft(int n) =>
      id ? '$n hari lagi, termasuk hari ini' : (n == 1 ? 'Today is the last day' : '$n days left, with today');
  String get markHow => id
      ? 'Di bawah halaman mushaf, ketuk “Sudah baca sampai sini” setelah membaca. Membuka halaman saja tidak dihitung.'
      : 'Below the mushaf page, tap “Read up to here” after reading. Only opening a page does not count.';
  String get latePlan => id
      ? 'Tanggal khatam sudah lewat. Pilih tanggal baru, dan sisa halamannya dibagi lagi.'
      : 'The finish date has passed. Choose a new one, and the pages left are shared out again.';
  String get lastPageRead => id ? 'Halaman terakhir yang dibaca' : 'Last page read';
  String get noneRead => id ? 'Belum ada' : 'None yet';
  String get pageLess => id ? 'Satu halaman lebih sedikit' : 'One page less';
  String get pageMore => id ? 'Satu halaman lebih banyak' : 'One page more';
  String get readToHere => id ? 'Sudah baca sampai sini' : 'Read up to here';
  String get alreadyRead => id ? 'Sudah dibaca' : 'Read';
  String get undo => id ? 'Batalkan' : 'Undo';
  String get cancel => id ? 'Batal' : 'Cancel';
  String get endPlan => id ? 'Akhiri rencana' : 'End the plan';
  String get endPlanAbout => id
      ? 'Kemajuan rencana ini akan dihapus. Catatan dan penanda tetap ada.'
      : 'The progress of this plan will be deleted. Notes and bookmarks stay.';
  String get remind => id ? 'Pengingat harian' : 'Daily reminder';
  String get remindAbout => id
      ? 'Hanya jika bacaan hari ini belum selesai. Bekerja tanpa internet.'
      : 'Only while today’s pages are not read. Works without internet.';
  String get remindText => id ? 'Bacaan hari ini menunggu Anda.' : 'Today’s pages are waiting for you.';
  String get halfHourEarlier => id ? '30 menit lebih awal' : '30 minutes earlier';
  String get halfHourLater => id ? '30 menit lebih lambat' : '30 minutes later';
  String get prayerTimes => id ? 'Jadwal Salat' : 'Prayer Times';
  String get prayerSettings => id ? 'Pengaturan jadwal salat' : 'Prayer time settings';

  /// In the order of the Prayer enum.
  List<String> get prayers => id
      ? const ['Imsak', 'Subuh', 'Terbit', 'Dzuhur', 'Ashar', 'Maghrib', 'Isya']
      : const ['Imsak', 'Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  String get useLocation => id ? 'Gunakan lokasi saya' : 'Use my location';
  String get locationWhy => id
      ? 'Jadwal salat dan arah kiblat dihitung di ponsel ini dari perkiraan lokasi Anda. Kami tidak menerima lokasi Anda. Untuk mencari nama kecamatan atau kota, posisi Anda dikirim ke layanan peta Android (biasanya Google).'
      : 'Prayer times and the qibla are worked out on this phone from your approximate location. We never receive it. To find the name of your district or city, your position is sent to Android’s map service (usually Google).';
  String get locating => id ? 'Mencari lokasi…' : 'Finding your location…';
  String get updateLocation => id ? 'Perbarui lokasi' : 'Update location';
  String get locationDenied => id
      ? 'Izin lokasi belum diberikan. Izinkan lokasi untuk Sajadah di pengaturan ponsel, lalu coba lagi.'
      : 'Location is not allowed yet. Allow location for Sajadah in the phone’s settings, then try again.';
  String get locationOff =>
      id ? 'Lokasi ponsel mati. Nyalakan, lalu coba lagi.' : 'The phone’s location is off. Turn it on, then try again.';
  String get locationFailed => id
      ? 'Lokasi tidak ditemukan. Coba lagi di dekat jendela atau di luar ruangan.'
      : 'Your location was not found. Try again near a window or outdoors.';
  String nowUntil(String? time) =>
      time == null ? (id ? 'Sekarang' : 'Now') : (id ? 'Sekarang, sampai $time' : 'Now, until $time');
  String until(int hours, int minutes) =>
      id ? '${hours > 0 ? '$hours jam ' : ''}$minutes menit lagi' : 'in ${hours > 0 ? '$hours h ' : ''}$minutes min';
  String get method => id ? 'Metode perhitungan' : 'Calculation method';
  String get methodAngles => id ? 'Sudut Subuh / Isya' : 'Fajr / Isha angle';
  String get asrMethod => id ? 'Awal Ashar' : 'Start of Asr';
  String get asrStandard => id ? 'Syafi’i, Maliki, Hanbali' : 'Shafi’i, Maliki, Hanbali';
  String get asrHanafi => 'Hanafi';
  String get adjustments => id ? 'Koreksi waktu (menit)' : 'Adjust times (minutes)';
  String get adjustmentsNote => id
      ? 'Tambah atau kurangi menit agar sesuai dengan jadwal masjid Anda.'
      : 'Add or take away minutes to match your mosque’s timetable.';
  String get resetAdjustments => id ? 'Hapus semua koreksi' : 'Clear all adjustments';
  String minus(String p) => id ? 'Kurangi satu menit, $p' : 'One minute earlier, $p';
  String plus(String p) => id ? 'Tambah satu menit, $p' : 'One minute later, $p';
  String get kemenagNote => id
      ? 'Dicocokkan dengan jadwal Kemenag 2026 di beberapa kota, tetapi bukan jadwal resmi. Selisih satu menit atau lebih bisa terjadi, karena Kemenag memakai satu titik acuan untuk setiap kota.'
      : 'Matched to Kemenag’s 2026 timetable in several cities, but not the official timetable. It can differ by a minute or more, as Kemenag uses one reference point for each city.';
  String get calculatedNote => id
      ? 'Waktu ini hasil perhitungan. Utamakan jadwal masjid setempat.'
      : 'These times are calculated. Your local mosque’s timetable comes first.';
  String get estimatedNote => id
      ? 'Di tempat ini senja berlangsung sangat lama pada tanggal ini, jadi Subuh atau Isya diperkirakan dari panjang malam.'
      : 'Twilight lasts very long here on this date, so Fajr or Isha is estimated from the length of the night.';
  String get noTimeNote => id
      ? 'Matahari tidak terbit atau tidak terbenam di sini pada tanggal ini, jadi sebagian waktu tidak dapat dihitung.'
      : 'The sun does not rise or set here on this date, so some times cannot be calculated.';
  String get alerts => id ? 'Notifikasi waktu salat' : 'Prayer time notifications';
  String get alertsNote => id
      ? 'Bekerja tanpa internet. Jadwal 60 hari disimpan di ponsel setiap kali aplikasi dibuka.'
      : 'Works without internet. 60 days of times are saved on the phone each time you open the app.';
  String alertText(String p) => id ? 'Waktu salat $p telah tiba' : 'It is time to pray $p';
  String get alertsEnd => id
      ? 'Buka Sajadah untuk melanjutkan notifikasi waktu salat.'
      : 'Open Sajadah to keep the prayer time notifications going.';
  String get alertsDenied => id
      ? 'Notifikasi untuk Sajadah belum diizinkan di ponsel ini.'
      : 'Notifications for Sajadah are not allowed on this phone.';
  String get alertsLate => id
      ? 'Notifikasi bisa terlambat beberapa menit. Izinkan alarm agar tepat waktu.'
      : 'Notifications can be some minutes late. Allow alarms to get them on time.';
  String get phoneSettings => id ? 'Buka pengaturan' : 'Open settings';
  String get qibla => id ? 'Arah Kiblat' : 'Qibla';

  /// North, east, south and west on the compass.
  List<String> get compassPoints => id ? const ['U', 'T', 'S', 'B'] : const ['N', 'E', 'S', 'W'];
  String get qiblaFacing => id ? 'Anda menghadap kiblat' : 'You are facing the qibla';
  String qiblaTurn(int degrees) {
    final n = degrees.abs();
    return id ? 'Putar $n° ke ${degrees > 0 ? 'kanan' : 'kiri'}' : 'Turn $n° to the ${degrees > 0 ? 'right' : 'left'}';
  }

  String qiblaDetail(String degrees, String km) =>
      id ? '$degrees° dari utara sejati · $km km ke Ka’bah' : '$degrees° from true north · $km km to the Kaaba';
  String get compassFlat => id ? 'Pegang ponsel mendatar.' : 'Hold the phone flat.';
  String get compassWeak => id
      ? 'Kompas kurang akurat. Gerakkan ponsel membentuk angka 8, dan jauhkan dari logam atau magnet.'
      : 'The compass is not accurate now. Move the phone in a figure 8, away from metal and magnets.';
  String get compassNone => id
      ? 'Ponsel ini tidak memiliki sensor kompas. Gambar menunjukkan arah kiblat dengan utara di atas.'
      : 'This phone has no compass sensor. The drawing shows the qibla with north at the top.';
  String get qiblaNote => id
      ? 'Kompas ponsel bisa meleset beberapa derajat. Casing bermagnet, mobil, dan rangka besi mengganggunya. Di masjid, ikuti arah safnya.'
      : 'A phone compass can be some degrees off. Magnetic cases, cars and steel frames disturb it. In a mosque, follow its rows.';
}
