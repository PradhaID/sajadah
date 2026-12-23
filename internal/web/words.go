package web

// Words holds the interface text of one language.
type Words struct {
	Lang, Prefix, OtherLang, OtherPrefix, OtherName                         string
	Site, Tagline, Surah, Juz, Page, Ayat, Of, Go, GoHint                   string
	Continue, Notes, Settings, Close, Weight, Bold, Light                   string
	Theme, Auto, Day, Night, Tajweed, On, Off, Translation                  string
	None, Both, Size, Smaller, Larger, Save, Next, Previous                 string
	Contents, NotReviewed, Footnotes, Note, NoRule, WordTajweed, Sources    string
	Panel, TapWord, KeepLearning                                            string
	Copy, Copied, CopyFailed, Share, LinkCopied, NextAyah, Picked, PickHint string
	NoNotes, NotesAbout, AyahOf, AllNotes                                   string
	NotFound, NotFoundText, Home, Skip, TextFrom, Version, From             string
	Learn, LearnTitle, LearnAbout, Lesson, Rewriting                        string
	LessonUnchecked, AdaptedFrom, AdaptedNote, TranslatedNote               string
	DrillAbout, NewLetters, ReadAloud, JoinLetters                          string
	ExamplesFrom, About, HowTo, Contact, Terms, Privacy                     string
	GuideTitle, Guide, GuideAbout, GuideNote, Marked, InLines, SameColour   string
	ColourLight, ColourDark, InLessons, AllRules                            string
	SignsTitle, SignsQuick, Signs, SignsAbout, SignsNote, Times             string
	Calendar, CalendarAbout, HijriNote, NeedsScript, DateNote               string
	Today, PreviousMonth, NextMonth, YourMarks, Delete, HasNote             string
	Search, Results, NoResults, SearchHelp, Surahs                          string
	NextLesson, PreviousLesson, Menu                                        string
	Loading, Failed, Retry                                                  string
	// Prayer times.
	PrayerCityHead, PrayerNear, PrayerTimes, PrayerTitle, PrayerAbout, PrayerCityTitle, PrayerCityAbout, UseLocation, LocationWhy, ChooseCity, OtherCities, LastCity, YourPlace, Finding, Denied, NotFound2, NextPrayer, InHours, InMinutes, DayWord, Next30, MethodWord, AsrWord, AsrStandard, ForgetPlace, KemenagNote, CalculatedNote, EstimatedNote, MissingNote, HowCounted, HowCountedText string
	Prayers                                                                                                                                                                                                                                                                                                                                                                                      []string // in the order of prayer.Day
	// For search engines and link previews. The surah names and numbers are filled in.
	HomeAbout, SurahTitle, SurahAbout, AyahTitle, AyahHeading string
	RuleTitle, RuleAbout                                      string
	Rules                                                     map[string]string
}

var languages = map[string]*Words{
	"en": {
		Lang: "en", Prefix: "", OtherLang: "id", OtherPrefix: "/id", OtherName: "Indonesia",
		Site: "Quran Digital", Tagline: "Read the Quran with tajweed colours", Surah: "Surah", Juz: "Juz", Page: "Page", Ayat: "ayat", Of: "of",
		Go: "Go", GoHint: "Search words, a surah or 2:255", Continue: "Continue reading", Notes: "Your notes", Settings: "Settings", Close: "Close",
		Weight: "Quran text", Bold: "Bold", Light: "Light", Theme: "Appearance", Auto: "Automatic", Day: "Light", Night: "Dark",
		Tajweed: "Tajweed colours", On: "On", Off: "Off", Translation: "Translation", None: "None", Both: "Both",
		Size: "Size", Smaller: "Smaller", Larger: "Larger", Save: "Save", Next: "Next page", Previous: "Previous page", Contents: "Contents",
		NotReviewed: "The tajweed colours have not been checked by a scholar yet.", Footnotes: "Footnotes", Note: "Your note", Panel: "Side panel", KeepLearning: "Continue learning", Copy: "Copy", AyahOf: "Ayah %d of %d", NoNotes: "No notes yet. Tap a word in the reader and write in Your note.", NotesAbout: "Every note you wrote, by ayah. They stay in this browser only.", AllNotes: "Notes page", Copied: "Copied", CopyFailed: "Copy failed", Share: "Share", LinkCopied: "Link copied", NextAyah: "Add next ayah", Picked: "ayahs chosen", PickHint: "Shift-click another word to choose several ayahs.", TapWord: "Tap a word on the page to see its tajweed and the translation of its ayah.", NoRule: "No tajweed rule marked in this word.", WordTajweed: "Tajweed in this word",
		Sources: "Sources and licences", NotFound: "Page not found", NotFoundText: "This surah or ayah does not exist.", Home: "Home", Skip: "Skip to the page",
		TextFrom: "Quran text", Version: "version", From: "from", Loading: "Loading…", Failed: "This page could not be loaded.", Retry: "Try again",
		GuideTitle: "Tajweed rules with colours and examples from the Quran", Guide: "Tajweed Guide", GuideAbout: "The tajweed rules coloured in this mushaf, such as ghunnah, ikhfa, iqlab, idgham, qalqalah and madd: the colour of each, how often it is marked, and examples from the Quran.",
		GuideNote: "This guide shows where each rule is marked. What the rules mean is explained in the lessons, which no ustadz has checked yet.",
		Marked:    "places marked", InLines: "printed lines", SameColour: "Same colour", ColourLight: "light background", ColourDark: "dark background", InLessons: "Lessons", AllRules: "All rules",
		SignsTitle: "Waqf signs and their meanings: when to stop and when to continue", SignsQuick: "At a glance", Signs: "Waqf Signs", SignsAbout: "What each waqf sign in the Quran means, from must stop to do not stop, with its colour, how often it appears and examples.", Times: "times",
		SignsNote:   "No ustadz has checked these explanations yet. The colours are for learning here; the mushaf pages do not use them.",
		PrayerTimes: "Prayer Times", PrayerTitle: "Prayer times today in Indonesia and where you are", PrayerAbout: "Today’s prayer times and the next 30 days, for 45 Indonesian cities from Banda Aceh to Merauke, or for where you are.", PrayerCityHead: "Prayer times in %s today", PrayerNear: "For %s and the area around it. Prayer comes about one minute earlier for every 28 km to the east, and later to the west.", PrayerCityTitle: "Prayer times in %s today", PrayerCityAbout: "Prayer times in %s on %s: %s (%s). With the next 30 days.", UseLocation: "Use my location", LocationWhy: "Your browser works out the times from your location. We never receive it.", ChooseCity: "Choose a city", OtherCities: "Other cities or your location", LastCity: "Last city", YourPlace: "Your location", Finding: "Finding your location…", Denied: "Location is not allowed. Choose a city below, or allow location for this site in your browser and try again.", NotFound2: "Your location was not found. Choose a city below, or try again.", NextPrayer: "Next prayer", InHours: "in {h} h {m} min", InMinutes: "in {m} min", DayWord: "Date", Next30: "The next 30 days", MethodWord: "Calculation method (Fajr / Isha angle)", AsrWord: "Start of Asr", AsrStandard: "Shafi’i, Maliki, Hanbali", ForgetPlace: "Forget my location", KemenagNote: "Matched to Kemenag’s 2026 timetable in several cities, but not the official timetable. It can differ by a minute or more, as Kemenag uses one reference point for each city.", CalculatedNote: "These times are calculated. Your local mosque’s timetable comes first.", EstimatedNote: "Twilight lasts very long here on this date, so Fajr or Isha is estimated from the length of the night.", MissingNote: "The sun does not rise or set here on this date, so some times cannot be calculated.", HowCounted: "How the times are calculated", HowCountedText: "The times come from the position of the sun at the centre of the city. For Indonesia, Fajr starts when the sun is 20° below the horizon and Isha when it is 18° below. Asr starts when a shadow is as long as the object, plus its shadow at noon. Imsak is 10 minutes before Fajr. The other times have about two minutes added for safety, fitted to Kemenag’s published 2026 timetable. In a sample of 525 published times, 92% were equal and the rest were one minute apart. No scholar has checked these times yet.",
		Prayers:  []string{"Imsak", "Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha"},
		Calendar: "Calendar", CalendarAbout: "Write a note on any day, such as the start of a reading plan. Notes stay in this browser.",
		HijriNote:   "Hijri dates follow the Umm al-Qura calendar and can differ by a day from the dates announced in Indonesia.",
		NeedsScript: "The calendar needs JavaScript.", DateNote: "Note for this day", Today: "Today", PreviousMonth: "Previous month", NextMonth: "Next month",
		YourMarks: "Your date notes", Delete: "Delete", HasNote: "has a note",
		Search: "Search", Results: "ayat found", NoResults: "No ayat found.", Surahs: "Surahs with this name",
		SearchHelp: "Try fewer or shorter words. You can search in English, Indonesian or Arabic, with or without vowel marks.",
		Learn:      "Learn", LearnTitle: "Learn to Read the Quran", LearnAbout: "Lessons from the first letters to the tajweed rules, in six levels.", Lesson: "Lesson",
		Rewriting:       "The explanation for this lesson is being rewritten and will be checked by a teacher before it is published.",
		LessonUnchecked: "This explanation has not been checked by a teacher (ustadz) yet.",
		DrillAbout:      "Read from right to left. Every letter here has a fathah, so it is read with an a sound: ba, ta, tha. Read each one aloud, then check the reading below it.",
		NewLetters:      "New letters",
		ReadAloud:       "Read aloud",
		JoinLetters:     "Apart, then joined",
		AdaptedFrom:     "Adapted from",
		AdaptedNote:     "Shortened and reworded; the articles' Arabic examples are not used. This explanation is under the same licence, CC BY-SA 4.0.",
		TranslatedNote:  "Part of this English text is translated from the Indonesian article.",
		ExamplesFrom:    "Examples from the Quran. Only the letters of this rule are coloured.",
		About:           "About", HowTo: "How to Use", Contact: "Contact", Privacy: "Privacy", Terms: "Terms & Conditions", NextLesson: "Next lesson", PreviousLesson: "Previous lesson", Menu: "More pages",
		HomeAbout:  "Read all 114 surahs of the Quran online, page by page as in the printed Madinah mushaf, with tajweed colours, English and Indonesian translations and lessons. Free, without ads.",
		SurahTitle: "Surah %s (%s): translation and tajweed", SurahAbout: "Read Surah %s (%s): %d ayat, from page %d of the Madinah mushaf, with tajweed colours and an English translation.",
		AyahTitle: "Surah %s %s: translation and tajweed", AyahHeading: "Surah %s %s", RuleTitle: "tajweed examples from the Quran",
		RuleAbout: "%s in the Quran: %d places marked in %d printed lines, its tajweed colour, and %d examples to look at.",
		Rules: map[string]string{
			"ghunnah": "Ghunnah", "hamzat_wasl": "Hamzat wasl", "idghaam_ghunnah": "Idgham with ghunnah", "idghaam_mutajanisayn": "Idgham mutajanisayn",
			"idghaam_mutaqaribayn": "Idgham mutaqaribayn", "idghaam_no_ghunnah": "Idgham without ghunnah", "idghaam_shafawi": "Idgham shafawi",
			"ikhfa": "Ikhfa", "ikhfa_shafawi": "Ikhfa shafawi", "iqlab": "Iqlab", "lam_shamsiyyah": "Lam shamsiyyah", "madd_2": "Madd, 2 counts",
			"madd_246": "Madd, 2, 4 or 6 counts", "madd_6": "Madd, 6 counts", "madd_munfasil": "Madd munfasil", "madd_muttasil": "Madd muttasil",
			"qalqalah": "Qalqalah", "silent": "Silent letter",
		},
	},
	"id": {
		Lang: "id", Prefix: "/id", OtherLang: "en", OtherPrefix: "", OtherName: "English",
		Site: "Al-Quran Digital", Tagline: "Baca Al-Quran dengan warna tajwid", Surah: "Surah", Juz: "Juz", Page: "Halaman", Ayat: "ayat", Of: "dari",
		Go: "Buka", GoHint: "Cari kata, surah, atau 2:255", Continue: "Lanjutkan membaca", Notes: "Catatan Anda", Settings: "Pengaturan", Close: "Tutup",
		Weight: "Tulisan Al-Quran", Bold: "Tebal", Light: "Tipis", Theme: "Tampilan", Auto: "Otomatis", Day: "Terang", Night: "Gelap",
		Tajweed: "Warna tajwid", On: "Nyala", Off: "Mati", Translation: "Terjemahan", None: "Tidak ada", Both: "Keduanya",
		Size: "Ukuran", Smaller: "Lebih kecil", Larger: "Lebih besar", Save: "Simpan", Next: "Halaman berikutnya", Previous: "Halaman sebelumnya", Contents: "Daftar isi",
		NotReviewed: "Warna tajwid belum diperiksa oleh ustadz.", Footnotes: "Catatan kaki", Note: "Catatan Anda", Panel: "Panel samping", KeepLearning: "Lanjutkan belajar", Copy: "Salin", AyahOf: "Ayat %d dari %d", NoNotes: "Belum ada catatan. Ketuk kata di halaman baca, lalu tulis di Catatan Anda.", NotesAbout: "Semua catatan Anda, menurut ayat. Catatan hanya tersimpan di peramban ini.", AllNotes: "Halaman catatan", Copied: "Tersalin", CopyFailed: "Gagal menyalin", Share: "Bagikan", LinkCopied: "Tautan tersalin", NextAyah: "Tambah ayat berikutnya", Picked: "ayat dipilih", PickHint: "Shift-klik kata lain untuk memilih beberapa ayat.", TapWord: "Ketuk kata di halaman untuk melihat tajwid dan terjemahan ayatnya.", NoRule: "Tidak ada hukum tajwid yang ditandai pada kata ini.", WordTajweed: "Tajwid pada kata ini",
		Sources: "Sumber dan lisensi", NotFound: "Halaman tidak ditemukan", NotFoundText: "Surah atau ayat ini tidak ada.", Home: "Beranda", Skip: "Langsung ke halaman",
		TextFrom: "Teks Al-Quran", Version: "versi", From: "dari", Loading: "Memuat…", Failed: "Halaman ini gagal dimuat.", Retry: "Coba lagi",
		GuideTitle: "Hukum tajwid dengan warna dan contoh dalam Al-Quran", Guide: "Panduan Tajwid", GuideAbout: "Hukum tajwid yang diberi warna di mushaf ini, seperti ghunnah, ikhfa, iqlab, idgham, qalqalah, dan mad: warnanya, berapa kali ditandai, dan contohnya dari Al-Quran.",
		GuideNote: "Panduan ini menunjukkan di mana setiap hukum ditandai. Arti hukum-hukum itu dijelaskan dalam pelajaran, yang belum diperiksa oleh ustadz.",
		Marked:    "tempat ditandai", InLines: "baris cetak", SameColour: "Warna yang sama", ColourLight: "latar terang", ColourDark: "latar gelap", InLessons: "Pelajaran", AllRules: "Semua hukum",
		SignsTitle: "Tanda waqaf dan artinya: kapan berhenti dan kapan lanjut", SignsQuick: "Ringkasan", Signs: "Tanda Waqaf", SignsAbout: "Arti setiap tanda waqaf dalam Al-Quran, dari wajib berhenti sampai dilarang berhenti, dengan warna, jumlah kemunculan, dan contohnya.", Times: "kali",
		SignsNote:   "Penjelasan ini belum diperiksa oleh ustadz. Warnanya untuk belajar di halaman ini; halaman mushaf tidak memakainya.",
		PrayerTimes: "Jadwal Salat", PrayerTitle: "Jadwal salat (sholat) hari ini di Indonesia dan di lokasi Anda", PrayerAbout: "Jadwal salat hari ini dan 30 hari ke depan untuk 45 kota di Indonesia, dari Banda Aceh sampai Merauke, atau untuk lokasi Anda.", PrayerCityHead: "Jadwal salat %s hari ini", PrayerNear: "Jadwal sholat (shalat) untuk %s dan sekitarnya. Waktu salat lebih awal sekitar satu menit untuk setiap 28 km ke arah timur, dan lebih lambat ke arah barat.", PrayerCityTitle: "Jadwal Sholat %s Hari Ini", PrayerCityAbout: "Jadwal sholat (shalat) dan imsak %s dan sekitarnya, %s: %s (%s). Lengkap dengan 30 hari ke depan.", UseLocation: "Gunakan lokasi saya", LocationWhy: "Browser Anda menghitung jadwal dari lokasi Anda. Kami tidak menerima lokasi Anda.", ChooseCity: "Pilih kota", OtherCities: "Kota lain atau lokasi Anda", LastCity: "Kota terakhir", YourPlace: "Lokasi Anda", Finding: "Mencari lokasi…", Denied: "Lokasi tidak diizinkan. Pilih kota di bawah, atau izinkan lokasi untuk situs ini di browser lalu coba lagi.", NotFound2: "Lokasi tidak ditemukan. Pilih kota di bawah, atau coba lagi.", NextPrayer: "Salat berikutnya", InHours: "{h} jam {m} menit lagi", InMinutes: "{m} menit lagi", DayWord: "Tanggal", Next30: "30 hari ke depan", MethodWord: "Metode perhitungan (sudut Subuh / Isya)", AsrWord: "Awal Ashar", AsrStandard: "Syafi’i, Maliki, Hanbali", ForgetPlace: "Lupakan lokasi saya", KemenagNote: "Dicocokkan dengan jadwal Kemenag 2026 di beberapa kota, tetapi bukan jadwal resmi. Selisih satu menit atau lebih bisa terjadi, karena Kemenag memakai satu titik acuan untuk setiap kota.", CalculatedNote: "Waktu ini hasil perhitungan. Utamakan jadwal masjid setempat.", EstimatedNote: "Di tempat ini senja berlangsung sangat lama pada tanggal ini, jadi Subuh atau Isya diperkirakan dari panjang malam.", MissingNote: "Matahari tidak terbit atau tidak terbenam di sini pada tanggal ini, jadi sebagian waktu tidak dapat dihitung.", HowCounted: "Cara menghitung jadwal", HowCountedText: "Jadwal dihitung dari posisi matahari di pusat kota. Untuk Indonesia, Subuh dimulai saat matahari 20° di bawah ufuk dan Isya saat matahari 18° di bawah ufuk. Ashar dimulai saat panjang bayangan sama dengan tinggi bendanya, ditambah bayangan saat tengah hari. Imsak 10 menit sebelum Subuh. Waktu lainnya ditambah sekitar dua menit sebagai ihtiyat (pengaman), disesuaikan dengan jadwal Kemenag 2026. Dari 525 waktu yang dibandingkan, 92% sama dan sisanya berselisih satu menit. Jadwal ini belum diperiksa oleh ustadz.",
		Prayers:  []string{"Imsak", "Subuh", "Terbit", "Dzuhur", "Ashar", "Maghrib", "Isya"},
		Calendar: "Kalender", CalendarAbout: "Tulis catatan pada hari mana pun, misalnya awal rencana membaca. Catatan tersimpan di browser ini.",
		HijriNote:   "Tanggal Hijriah mengikuti kalender Umm al-Qura dan bisa berbeda satu hari dari tanggal yang diumumkan di Indonesia.",
		NeedsScript: "Kalender memerlukan JavaScript.", DateNote: "Catatan untuk hari ini", Today: "Hari ini", PreviousMonth: "Bulan sebelumnya", NextMonth: "Bulan berikutnya",
		YourMarks: "Catatan tanggal Anda", Delete: "Hapus", HasNote: "ada catatan",
		Search: "Cari", Results: "ayat ditemukan", NoResults: "Tidak ada ayat yang ditemukan.", Surahs: "Surah dengan nama ini",
		SearchHelp: "Coba kata yang lebih sedikit atau lebih pendek. Anda bisa mencari dalam bahasa Indonesia, Inggris, atau Arab, dengan atau tanpa harakat.",
		Learn:      "Belajar", LearnTitle: "Belajar Membaca Al-Quran", LearnAbout: "Pelajaran dari huruf pertama sampai hukum tajwid, dalam enam level.", Lesson: "Pelajaran",
		Rewriting:       "Penjelasan pelajaran ini sedang ditulis ulang dan akan diperiksa oleh guru sebelum diterbitkan.",
		LessonUnchecked: "Penjelasan ini belum diperiksa oleh ustadz.",
		DrillAbout:      "Bacalah dari kanan ke kiri. Setiap huruf di sini berharakat fathah, jadi dibaca dengan bunyi a: ba, ta, tsa. Bacalah satu per satu dengan suara, lalu cocokkan dengan bacaan di bawahnya.",
		NewLetters:      "Huruf baru",
		ReadAloud:       "Bacalah",
		JoinLetters:     "Terpisah, lalu bersambung",
		AdaptedFrom:     "Diadaptasi dari",
		AdaptedNote:     "Diringkas dan diubah kata-katanya; contoh berbahasa Arab dari artikel tidak dipakai. Penjelasan ini memakai lisensi yang sama, CC BY-SA 4.0.",
		TranslatedNote:  "Sebagian teks bahasa Indonesia ini diterjemahkan dari artikel bahasa Inggris.",
		ExamplesFrom:    "Contoh dari Al-Quran. Hanya huruf yang terkena hukum ini yang diberi warna.",
		About:           "Tentang", HowTo: "Cara Menggunakan", Contact: "Kontak", Privacy: "Privasi", Terms: "Syarat & Ketentuan", NextLesson: "Pelajaran berikutnya", PreviousLesson: "Pelajaran sebelumnya", Menu: "Halaman lain",
		HomeAbout:  "Baca 114 surah Al-Quran online, halaman demi halaman seperti mushaf Madinah cetak, dengan warna tajwid, terjemahan bahasa Indonesia dan Inggris, serta pelajaran. Gratis, tanpa iklan.",
		SurahTitle: "Surah %s (%s): terjemahan dan tajwid", SurahAbout: "Baca Surah %s (%s): %d ayat, mulai halaman %d mushaf Madinah, dengan warna tajwid dan terjemahan bahasa Indonesia.",
		AyahTitle: "Surah %s ayat %s: terjemahan dan tajwid", AyahHeading: "Surah %s ayat %s", RuleTitle: "contoh tajwid dari Al-Quran",
		RuleAbout: "%s dalam Al-Quran: %d tempat ditandai pada %d baris cetak, warna tajwidnya, dan %d contoh untuk dilihat.",
		Rules: map[string]string{
			"ghunnah": "Ghunnah", "hamzat_wasl": "Hamzah washal", "idghaam_ghunnah": "Idgham bighunnah", "idghaam_mutajanisayn": "Idgham mutajanisain",
			"idghaam_mutaqaribayn": "Idgham mutaqaribain", "idghaam_no_ghunnah": "Idgham bilaghunnah", "idghaam_shafawi": "Idgham syafawi (mimi)",
			"ikhfa": "Ikhfa", "ikhfa_shafawi": "Ikhfa syafawi", "iqlab": "Iqlab", "lam_shamsiyyah": "Lam syamsiyah", "madd_2": "Mad 2 harakat",
			"madd_246": "Mad 2, 4 atau 6 harakat", "madd_6": "Mad 6 harakat", "madd_munfasil": "Mad munfashil", "madd_muttasil": "Mad muttashil",
			"qalqalah": "Qalqalah", "silent": "Huruf yang tidak dibaca",
		},
	},
}
