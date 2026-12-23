package web

import (
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"
	"time"

	"github.com/PradhaID/sajadah/internal/prayer"
	"github.com/PradhaID/sajadah/internal/quran"
)

func httpGet(h http.HandlerFunc, city string) *httptest.ResponseRecorder {
	r, w := httptest.NewRequest("GET", "/", nil), httptest.NewRecorder()
	r.SetPathValue("city", city)
	h(w, r)
	return w
}

func TestPrayerPages(t *testing.T) {
	t.Parallel()
	real := open(t)
	c := &Server{release: real.release, pages: real.pages, version: real.version}       // the shared server keeps its own clock
	c.now = func() time.Time { return time.Date(2026, 12, 31, 16, 30, 0, 0, time.UTC) } // 23:30 in Jakarta, already 2027 in Makassar and Jayapura
	for city, want := range map[string]string{"jakarta": "Kamis, 31 Desember 2026", "makassar": "Jumat, 1 Januari 2027", "jayapura": "Jumat, 1 Januari 2027"} {
		w := httpGet(c.prayerCity(languages["id"]), city)
		if w.Code != http.StatusOK || !strings.Contains(w.Body.String(), want) {
			t.Errorf("%s: %d, lacks %q", city, w.Code, want)
		}
		if n := strings.Count(w.Body.String(), `<th scope="row">`); n != 30 {
			t.Errorf("%s: %d days", city, n)
		}
	}
	body := httpGet(c.prayerCity(languages["en"]), "jakarta").Body.String()
	at := prayer.Times(prayer.Cities[13], 2026, 12, 31)
	if prayer.Cities[13].Name != "Jakarta" || !strings.Contains(body, "Fajr "+at[prayer.Fajr].Format("15:04")) || !strings.Contains(body, "Thursday, 31 December 2026") {
		t.Error("Jakarta's description lacks its times")
	}
	s := real
	if w := get(s, "/prayer-times/atlantis"); w.Code != http.StatusNotFound {
		t.Error(w.Code)
	}
	list := get(s, "/id/prayer-times")
	if n := strings.Count(list.Body.String(), "data-city="); n != len(prayer.Cities) || !strings.Contains(list.Body.String(), "45 kota") || n != 45 {
		t.Errorf("%d cities", n)
	}
	if !strings.Contains(list.Header().Get("Permissions-Policy"), "geolocation=(self)") {
		t.Error("location is not allowed")
	}
}

// The plain text holds every ayah and its translation exactly as in the packs.
func TestPlain(t *testing.T) {
	t.Parallel()
	s := open(t)
	core := s.release.Core
	for prefix, lang := range map[string]string{"": "en", "/id": "id"} {
		w := get(s, prefix+"/36.md")
		body := w.Body.String()
		if w.Code != http.StatusOK || w.Header().Get("Link") != "<"+Origin+prefix+`/36>; rel="canonical"` {
			t.Error(w.Code, w.Header())
		}
		for n := 1; n <= core.Surahs[35].Ayat; n++ {
			i, _ := core.Index(quran.Key{Surah: 36, Ayah: n})
			if !strings.Contains(body, "\n"+core.AyahText(36, n)+"\n") || !strings.Contains(body, "\n"+s.release.Translations[lang].Ayat[i]+"\n") {
				t.Errorf("%s 36:%d differs", lang, n)
			}
		}
		if !strings.Contains(body, "https://tanzil.net") || !strings.Contains(body, s.release.Translations[lang].URL) {
			t.Error("no sources")
		}
	}
	one := get(s, "/2:255.md").Body.String()
	if !strings.Contains(one, core.AyahText(2, 255)) || strings.Contains(one, core.AyahText(2, 256)) {
		t.Error("2:255.md is not that ayah alone")
	}
	for _, p := range []string{"/2:287.md", "/115.md", "/.md", "/2.md.md"} {
		if w := get(s, p); w.Code != http.StatusNotFound {
			t.Errorf("%s: %d", p, w.Code)
		}
	}
	if !strings.Contains(get(s, "/id/2:255").Body.String(), `type="text/markdown" href="`+Origin+`/id/2:255.md"`) {
		t.Error("the page does not name its plain text")
	}
}

func TestPrayerSearch(t *testing.T) {
	t.Parallel()
	for q, want := range map[string]string{
		"jadwal sholat hari ini bandung": "/prayer-times/bandung", "jadwal shalat makassar": "/prayer-times/makassar",
		"jadwal sholat aceh dan sekitarnya": "/prayer-times/banda-aceh", "Jadwal Salat Kota Solo 2026": "/prayer-times/surakarta",
		"imsakiyah bandar lampung": "/prayer-times/bandar-lampung", "jam maghrib palangkaraya": "/prayer-times/palangka-raya",
		"waktu subuh jogja": "/prayer-times/yogyakarta", "prayer times jakarta": "/prayer-times/jakarta", "adzan magrib medan": "/prayer-times/medan",
		"jadwal solat tanjung pinang": "/prayer-times/tanjungpinang", "jadwal sholat": "/prayer-times", "jadwal sholat hari ini": "/prayer-times",
		// Searches of the Quran stay searches.
		"waktu shalat": "", "sabar dan shalat": "", "prayer": "", "salat": "", "fajr": "", "bandung": "", "solo": "", "malang": "", "sholawat": "",
	} {
		w := get(open(t), "/id/go?q="+url.QueryEscape(q))
		if to := w.Header().Get("Location"); want != "" && to != "/id"+want || want == "" && !strings.HasPrefix(to, "/id/search?") {
			t.Errorf("%s: %s", q, to)
		}
	}
	slugs := map[string]bool{}
	for _, c := range prayer.Cities {
		slugs[c.Slug] = true
	}
	for name, slug := range alsoCalled {
		if !slugs[slug] {
			t.Errorf("%s leads to no city", name)
		}
	}
	if body := get(open(t), "/id/search?q=waktu+shalat").Body.String(); !strings.Contains(body, `<a href="/id/prayer-times"><span class="min-w-0`) {
		t.Error("the search does not offer the prayer times")
	}
	body := get(open(t), "/id/prayer-times/surakarta").Body.String()
	for _, want := range []string{"<title>Jadwal Sholat Surakarta Hari Ini", "shalat", "Surakarta (Solo) dan sekitarnya"} {
		if !strings.Contains(body, want) {
			t.Errorf("lacks %q", want)
		}
	}
}
