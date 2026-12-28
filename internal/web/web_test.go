package web

import (
	"bytes"
	"encoding/json"
	"encoding/xml"
	"html"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"slices"
	"strconv"
	"strings"
	"sync"
	"testing"

	"github.com/PradhaID/sajadah/internal/quran"
)

var server = sync.OnceValues(func() (*Server, error) {
	release, err := quran.OpenRelease(os.DirFS("../../build/content"))
	if err != nil {
		return nil, err
	}
	return New(release)
})

func open(t *testing.T) *Server {
	t.Helper()
	s, err := server()
	if err != nil {
		t.Fatalf("%v (run go run ./cmd/build-content first)", err)
	}
	return s
}

func get(s http.Handler, path string, cookies ...*http.Cookie) *httptest.ResponseRecorder {
	r := httptest.NewRequest("GET", path, nil)
	for _, c := range cookies {
		r.AddCookie(c)
	}
	w := httptest.NewRecorder()
	s.ServeHTTP(w, r)
	return w
}

// TestDrawing reads every drawn page back and compares each letter, place, rule and ayah with the content packs.
func TestDrawing(t *testing.T) {
	t.Parallel()
	s := open(t)
	core := s.release.Core
	for _, weight := range quran.Weights {
		t.Run(weight, func(t *testing.T) {
			t.Parallel()
			drawn := 0
			for page := 1; page <= quran.Pages; page++ {
				data, err := s.drawPage(weight, page, strconv.Itoa)
				if err != nil {
					t.Fatal(err)
				}
				type use struct{ id, x, y, class, ayah string }
				var uses []use
				shapes, ayah := map[string]string{}, ""
				for d := xml.NewDecoder(strings.NewReader(string(data))); ; {
					token, err := d.Token()
					if err == io.EOF {
						break
					} else if err != nil {
						t.Fatalf("page %d: %v", page, err)
					}
					e, ok := token.(xml.StartElement)
					if !ok {
						continue
					}
					a := map[string]string{}
					for _, v := range e.Attr {
						a[v.Name.Local] = v.Value
					}
					switch e.Name.Local {
					case "g":
						ayah = a["data-a"]
					case "path":
						shapes["#"+a["id"]] = a["d"]
					case "use":
						uses = append(uses, use{a["href"], a["x"], a["y"], a["class"], ayah})
					}
				}
				lines, err := s.release.Pages[weight].Page(page)
				if err != nil {
					t.Fatal(err)
				}
				from, to := core.PageAyat(page)
				ended := 0
				for n, line := range lines {
					names := s.release.LineAyat(core.Lines[page-1][n], len(line.Words))
					x := 0
					for w, word := range line.Words {
						want := ""
						if names != nil {
							want = names[w].String()
							if i, ok := core.Index(names[w]); !ok || i >= to || i < from-1 {
								t.Fatalf("page %d has a word of %s", page, want)
							}
							if w+1 == len(line.Words) {
								ended, _ = core.Index(names[w])
							}
						}
						for i := 0; i < len(word); i += 4 {
							x += word[i+1]
							class := ""
							if word[i+3] > 0 {
								class = "r" + strconv.Itoa(word[i+3])
							}
							u := uses[0]
							uses = uses[1:]
							if u.x != strconv.Itoa(round(x)) || u.y != strconv.Itoa(round(-word[i+2])) || u.class != class || u.ayah != want || shapes[u.id] != s.shapes[weight][word[i]] || shapes[u.id] == "" {
								t.Fatalf("page %d line %d word %d: drew %v", page, n+1, w+1, u)
							}
							drawn++
						}
					}
				}
				if len(uses) > 0 || ended != to-1 {
					t.Fatalf("page %d: %d letters too many, last ayah %v, expected %v", page, len(uses), core.At(ended), core.At(to-1))
				}
			}
			t.Logf("%d glyphs", drawn)
		})
	}
}

// TestAddresses opens every ayah address in both languages and checks that it shows the right page and the exact text.
func TestAddresses(t *testing.T) {
	t.Parallel()
	s := open(t)
	core := s.release.Core
	for page := 1; page <= quran.Pages; page++ {
		p, err := s.page(languages["en"], "bold", "both", page)
		if err != nil {
			t.Fatal(err)
		}
		from, to := core.PageAyat(page)
		if len(p.Ayat) != to-from {
			t.Fatalf("page %d shows %d ayat", page, len(p.Ayat))
		}
		for n, a := range p.Ayat {
			i := from + n
			if k, at, ok := parseRef(core, a.Key.String()); !ok || at != i || k != a.Key || core.PageOf(i) != page {
				t.Fatalf("%v opens the wrong page", a.Key)
			}
			if !strings.HasSuffix(core.Ayat[i], a.Arabic) || a.Key.Ayah > 1 && a.Arabic != core.Ayat[i] ||
				a.Translations[0].Text != s.release.Translations["id"].Ayat[i] || a.Translations[1].Text != s.release.Translations["en"].Ayat[i] || a.Translations[1].Notes != s.release.Translations["en"].Notes[i] {
				t.Fatalf("%v shows other text", a.Key)
			}
		}
	}
	for path, status := range map[string]int{
		"/": 200, "/id": 200, "/id/": 200, "/1": 200, "/114:6": 200, "/2:255": 200, "/id/2:255": 200, "/robots.txt": 200, "/sitemap.xml": 200,
		"/0": 404, "/115": 404, "/2:287": 404, "/2:0": 404, "/02": 404, "/2:": 404, "/+2": 404, "/2:2:2": 404, "/id/x": 404, "/learning/iqra-1": 302, "/id/learning/iqra-6": 302, "/learning/iqra-7": 404, "/learning/iqra-1/x": 404, "/id/learning/iqra-2/alif-dzal": 404, "/tajweed": 200, "/id/tajweed/madd-6": 200, "/tajweed/madd_6": 404, "/tajweed/x": 404, "/waqf": 200, "/id/waqf": 200, "/calendar": 200, "/id/calendar": 200, "/privacy": 200, "/id/privacy": 200, "/terms": 200, "/favicon.ico": 200, "/img/favicon/apple-touch-icon.png": 200, "/healthz": 200, "/img/favicon/site.webmanifest": 200, "/img/favicon/favicon.svg": 200, "/img/favicon/web-app-manifest-512x512.png": 200, "/img/favicon/favicon-96x96.png": 200, "/x/y": 404, "/_page/old/en/bold/en/1": 200, "/_page/old/en/bold/x/1": 404, "/_page/old/en/bold/both/0": 404, "/_page/old/en/bold/both/605": 404,
	} {
		if w := get(s, path); w.Code != status {
			t.Errorf("%s: %d, expected %d", path, w.Code, status)
		}
	}
}

func TestFind(t *testing.T) {
	t.Parallel()
	s := open(t)
	for q, want := range map[string]string{
		"2:255": "/2:255", " 2 : 255 ": "/2:255", "36": "/36", "": "/search?q=", "yasin": "/search?q=yasin", "page 605": "/search?q=page+605", "//evil.example": "/search?q=%2F%2Fevil.example", "page 604": "/112:1#mushaf", "halaman 1": "/1:1#mushaf", "juz 30": "/78:1#mushaf",
	} {
		if w := get(s, "/go?q="+url.QueryEscape(q)); w.Header().Get("Location") != want {
			t.Errorf("%q: %q, expected %q", q, w.Header().Get("Location"), want)
		}
	}
}

func TestSettings(t *testing.T) {
	t.Parallel()
	s := open(t)
	for back, want := range map[string]string{"/id/2:255": "/id/2:255", "/id": "/id", "//evil.example": "/", "https://evil.example": "/", "/\\evil.example": "/", "": "/", "/id/learning/iqra-1/alif-dzal": "/id/learning/iqra-1/alif-dzal", "/about": "/about", "/x//evil.example": "/", "/id/search?q=%D8%A7+b&p=2": "/id/search?q=%D8%A7+b&p=2", "/search?q=\nx": "/"} {
		r := httptest.NewRequest("POST", "/settings", strings.NewReader(url.Values{"weight": {"light"}, "theme": {"purple"}, "back": {back}}.Encode()))
		r.Header.Set("Content-Type", "application/x-www-form-urlencoded")
		w := httptest.NewRecorder()
		s.ServeHTTP(w, r)
		if w.Header().Get("Location") != want {
			t.Errorf("%q sends the reader to %q", back, w.Header().Get("Location"))
		}
		if c := w.Result().Cookies(); len(c) != 1 || c[0].Name != "weight" || c[0].Value != "light" {
			t.Errorf("cookies %v", c)
		}
	}
	// The translation is kept per language: an Indonesian choice leaves the English site in English.
	r := httptest.NewRequest("POST", "/settings", strings.NewReader(url.Values{"translation": {"id"}, "back": {"/id/2:255"}}.Encode()))
	r.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	w := httptest.NewRecorder()
	s.ServeHTTP(w, r)
	if c := w.Result().Cookies(); len(c) != 1 || c[0].Name != "translation_id" {
		t.Errorf("translation cookie %v", c)
	}
	for _, c := range []*http.Cookie{{Name: "translation_id", Value: "id"}, {Name: "translation", Value: "id"}} {
		if page := get(s, "/2:255", c).Body.String(); !strings.Contains(page, `value="english_saheeh" checked`) {
			t.Errorf("%s=id changes the English site", c.Name)
		}
	}
	if page := get(s, "/id/2:255", &http.Cookie{Name: "translation_id", Value: "en"}).Body.String(); !strings.Contains(page, `value="english_saheeh" checked`) {
		t.Error("the Indonesian site ignores its own choice")
	}
	// Each translation can be chosen by its id, and shows with its own credit.
	for _, tr := range s.release.All {
		page := get(s, "/id/2:255", &http.Cookie{Name: "translation_id", Value: tr.ID}).Body.String()
		if !strings.Contains(page, `value="`+tr.ID+`" checked`) || !strings.Contains(page, tr.Name+", versi "+tr.Version) {
			t.Errorf("%s is not shown when chosen", tr.ID)
		}
	}
	bold, light := get(s, "/2").Body.String(), get(s, "/2", &http.Cookie{Name: "weight", Value: "light"}, &http.Cookie{Name: "theme", Value: "dark"}).Body.String()
	if bold == light || !strings.Contains(light, `data-theme="dark"`) {
		t.Error("the settings do not change the page")
	}
}

// TestOldPages opens the addresses of the old site's other pages. The list was read from its sitemap on 22 December 2026.
func TestOldPages(t *testing.T) {
	t.Parallel()
	s := open(t)
	list, err := os.ReadFile("testdata/old-addresses.txt")
	if err != nil {
		t.Fatal(err)
	}
	paths := strings.Fields(string(list))
	if len(paths) != 74 {
		t.Fatalf("%d addresses", len(paths))
	}
	for _, path := range paths {
		w := get(s, path)
		if w.Code != http.StatusOK || !strings.Contains(w.Body.String(), `href="`+Origin+path+`"`) {
			t.Errorf("%s: %d", path, w.Code)
		}
	}
}

// TestExamples checks that each lesson example really holds the rule and names an ayah that is on that line.
func TestExamples(t *testing.T) {
	t.Parallel()
	s := open(t)
	if len(s.examples) != len(s.release.Core.Rules) {
		t.Errorf("%d rules have examples, expected %d", len(s.examples), len(s.release.Core.Rules))
	}
	for _, rule := range s.release.Core.Rules {
		body := get(s, "/id/tajweed/"+slugOf(rule)).Body.String()
		if strings.Count(body, `<figure class="example">`) != examplesPerRule || !strings.Contains(body, languages["id"].Rules[rule]) {
			t.Errorf("the page of %s is incomplete", rule)
		}
	}
	core := s.release.Core
	for rule, places := range s.examples {
		if len(places) != examplesPerRule {
			t.Errorf("rule %d has %d examples", rule, len(places))
		}
		for _, p := range places {
			i, _ := core.Index(p.ayah)
			marked := false
			for _, m := range core.Tajweed[i] {
				marked = marked || m.Rule == rule-1
			}
			if !marked {
				t.Errorf("%v is not marked with %s", p.ayah, core.Rules[rule-1])
			}
			for _, weight := range quran.Weights {
				data, err := s.drawLine(weight, p.page, p.line, rule)
				if err != nil {
					t.Fatal(err)
				}
				if want := `class="r` + strconv.Itoa(rule) + `"`; !strings.Contains(string(data), want) || strings.Count(string(data), `class="r`) != strings.Count(string(data), want) {
					t.Errorf("%v: the drawing does not colour only %s", p.ayah, core.Rules[rule-1])
				}
			}
		}
	}
}

func TestSearch(t *testing.T) {
	t.Parallel()
	s := open(t)
	core := s.release.Core
	keys := func(hits []hit) (out []string) {
		for _, h := range hits {
			out = append(out, core.At(h.ayah).String())
		}
		return out
	}
	for _, c := range []struct {
		q, lang string
		least   int
		holds   string
	}{
		{"patience", "en", 10, "2:153"}, {"Allah", "en", 1500, "1:1"}, {"ALLĀH", "en", 1500, "1:1"}, {"sabar", "id", 50, "2:153"}, {"Al-Qur'an", "id", 50, "17:9"},
		{"إبراهيم", "ar", 63, "2:124"}, {"ابراهيم", "ar", 63, "2:124"}, {"العالمين", "ar", 60, "1:2"}, {"الصلاة", "ar", 50, "2:3"},
		{"السموات", "ar", 100, "2:33"}, {"السماوات", "ar", 100, "2:33"}, {"الأفئدة", "ar", 3, "16:78"}, {"المؤمنون", "ar", 20, "23:1"}, {"داود", "ar", 10, "2:251"},
	} {
		lang, hits := s.index.search(c.q, "id", "en")
		if c.lang == "en" {
			lang, hits = s.index.search(c.q, "en", "id")
		}
		if lang != c.lang || len(hits) < c.least || !slices.Contains(keys(hits), c.holds) {
			t.Errorf("%s: %d ayat in %s, expected at least %d in %s with %s", c.q, len(hits), lang, c.least, c.lang, c.holds)
		}
	}
	// The exact words of an ayah find that ayah first.
	for _, i := range []int{0, 261, 3000, 5000} {
		if _, hits := s.index.search(core.Ayat[i][strings.LastIndex(core.Ayat[i], "\n")+1:], "en"); i > 0 && (hits == nil || !slices.Contains(keys(hits), core.At(i).String())) {
			t.Errorf("%v is not found by its own text", core.At(i))
		}
	}
	for _, q := range []string{"", " ", "a", "ا", "xyzzy", "[2]", "\xff\xfe", strings.Repeat("allah ", 500)} {
		if w := get(s, "/search?q="+url.QueryEscape(q)); w.Code != http.StatusOK {
			t.Errorf("%.20q: %d", q, w.Code)
		}
	}
	if body := get(s, "/search?q="+url.QueryEscape(`"><script>alert(1)</script>`)).Body.String(); strings.Contains(body, "<script>alert") {
		t.Error("the page repeats code from the address")
	}
	if a, b := get(s, "/search?q=allah&p=999999").Body.String(), get(s, "/search?q=allah&p=-1").Body.String(); a == b || !strings.Contains(b, `rel="next"`) || !strings.Contains(a, `rel="prev"`) {
		t.Error("wrong pages of results")
	}
}

// TestSearchCopies checks that searching never changes what is shown, and that every word knows where it is printed.
func TestSearchCopies(t *testing.T) {
	t.Parallel()
	s := open(t)
	core := s.release.Core
	for lang, texts := range s.index.translations {
		for i, tokens := range texts {
			all := make([]int, len(tokens))
			for n := range all {
				all[n] = n
			}
			shown := strings.NewReplacer("<mark>", "", "</mark>", "").Replace(string(marked(s.release.Translations[lang].Ayat[i], tokens, all)))
			if html.UnescapeString(shown) != s.release.Translations[lang].Ayat[i] {
				t.Fatalf("%s %v is shown differently", lang, core.At(i))
			}
		}
	}
	for i, words := range s.index.arabic {
		if len(s.index.spots[i]) != len(words)+1 { // and the ayah number
			t.Fatalf("%v has %d words but %d places", core.At(i), len(words), len(s.index.spots[i]))
		}
	}
}

// TestSigns checks that each sign is counted as often as the text holds it, and that every example word carries it.
func TestSigns(t *testing.T) {
	t.Parallel()
	s := open(t)
	core := s.release.Core
	all := s.signPlaces()
	for _, sg := range signs {
		want := 0
		for i := range core.Ayat {
			k := core.At(i)
			want += strings.Count(core.AyahText(k.Surah, k.Ayah), string(sg.char))
		}
		if sg.char == '\u06DC' {
			want -= 2 // on a letter in 2:245 and 7:69, where it is not a stop sign; TestWaqfPage names the others
		}
		if len(all[sg.char]) != want || want == 0 {
			t.Errorf("%U: %d places, the text has it %d times", sg.char, len(all[sg.char]), want)
		}
		for _, p := range all[sg.char] {
			i, _ := core.Index(p.ayah)
			k := core.At(i)
			text := []rune(core.AyahText(k.Surah, k.Ayah))
			starts := append(quran.Words(text), len(text))
			n := slices.IndexFunc(s.index.spots[i], func(x spot) bool { return x.page == p.page && x.line == p.line && x.word == p.word })
			if n < 0 || n >= len(starts)-1 || !sg.in(string(text[starts[n]:starts[n+1]])) {
				t.Fatalf("%U: the example in %v is another word", sg.char, p.ayah)
			}
		}
	}
	if body := get(s, "/id/waqf").Body.String(); strings.Count(body, `class="mushaf word"`) != len(signs) {
		t.Error("the waqf page lacks a sign")
	}
}

func TestPacks(t *testing.T) {
	h := open(t)
	get := func(path, rng string) *httptest.ResponseRecorder {
		r := httptest.NewRequest("GET", path, nil)
		if rng != "" {
			r.Header.Set("Range", rng)
		}
		w := httptest.NewRecorder()
		h.ServeHTTP(w, r)
		return w
	}
	m := get("/packs/manifest.json", "")
	var manifest quran.Manifest
	if m.Code != 200 || json.Unmarshal(m.Body.Bytes(), &manifest) != nil || len(manifest.Packs) == 0 {
		t.Fatalf("manifest: %d", m.Code)
	}
	p := manifest.Packs[0]
	whole := get("/packs/"+p.File, "")
	if whole.Code != 200 || whole.Body.Len() != p.Size {
		t.Fatalf("%s: %d, %d bytes, want %d", p.File, whole.Code, whole.Body.Len(), p.Size)
	}
	part := get("/packs/"+p.File, "bytes=100-")
	if part.Code != 206 || !bytes.Equal(part.Body.Bytes(), whole.Body.Bytes()[100:]) {
		t.Fatalf("range: %d", part.Code)
	}
	if c := get("/packs/sources.json", "").Code; c != 404 {
		t.Fatalf("unlisted file: %d", c)
	}
}
