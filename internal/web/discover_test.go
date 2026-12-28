package web

import (
	"encoding/json"
	"fmt"
	"html/template"
	"net/http"
	"os"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"testing"

	"github.com/PradhaID/sajadah/internal/quran"
)

func TestIndonesianNames(t *testing.T) {
	article, err := os.ReadFile("../../content/sources/surah-names-id-wikipedia-30156706.wikitext")
	if err != nil {
		t.Fatal(err)
	}
	names, err := quran.IndonesianNames(article)
	if err != nil {
		t.Fatal(err)
	}
	if os.Getenv("UPDATE_NAMES") != "" {
		data, _ := json.MarshalIndent(names, "", " ")
		if err := os.WriteFile("surah-names-id.json", append(data, '\n'), 0o644); err != nil {
			t.Fatal(err)
		}
		return
	}
	if !slices.Equal(names, namesID) {
		t.Error("surah-names-id.json differs from its source: run with UPDATE_NAMES=1")
	}
}

var (
	canonical = regexp.MustCompile(`rel="canonical" href="([^"]*)"`)
	graph     = regexp.MustCompile(`(?s)<script type="application/ld\+json">(.*?)</script>`)
	meta      = regexp.MustCompile(`name="description" content="([^"]*)"`)
	heading   = regexp.MustCompile(`<h1[^>]*>\s*</h1>`) // an empty one
	title     = regexp.MustCompile(`<title>([^<]*)`)
)

// TestOwnAyah: an ayah's address shows that ayah, its translation and its source before the page. A surah's address does not.
func TestOwnAyah(t *testing.T) {
	t.Parallel()
	s := open(t)
	core := s.release.Core
	var long atomic.Int32
	var wait sync.WaitGroup
	const parts = 4
	for part := range parts {
		wait.Go(func() {
			for i := part; i < len(core.Ayat); i += parts {
				drawing, err := s.drawAyah("bold", core.At(i))
				if err != nil {
					t.Error(err)
				} else if drawing == nil {
					long.Add(1)
				}
			}
		})
	}
	wait.Wait()
	t.Logf("%d ayat are too long to draw apart from their page", long.Load())
	for _, ref := range []string{"2:255", "2:256", "2:282", "114:6"} {
		k, i, _ := parseRef(core, ref)
		_, rest, _ := strings.Cut(get(s, "/"+ref).Body.String(), `<section class="own-ayah"`)
		own, _, ok := strings.Cut(rest, `<div id="mushaf">`)
		tr := s.release.Translations["en"]
		if !ok || !strings.Contains(own, template.HTMLEscapeString(tr.Ayat[i])) || !strings.Contains(own, core.AyahText(k.Surah, k.Ayah)) || !strings.Contains(own, tr.URL) {
			t.Errorf("%s does not begin with its ayah, translation and source", ref)
		}
		if strings.Contains(own, "<svg") != (ref != "2:282") {
			t.Errorf("%s: drawn or not, against its length", ref)
		}
	}
	for _, p := range []string{"/2", "/2:1", "/id/36"} {
		if strings.Contains(get(s, p).Body.String(), "own-ayah") {
			t.Errorf("%s shows one ayah above its page", p)
		}
	}
}

// TestDiscovery opens every page of the first sitemap, and one ayah of each surah: each names itself as the main address,
// has one heading, valid structured data, and its own title and description.
func TestDiscovery(t *testing.T) {
	t.Parallel()
	s := open(t)
	loc := regexp.MustCompile(`<loc>([^<]*)`)
	list := func(name string) (paths []string) {
		for _, m := range loc.FindAllStringSubmatch(get(s, name).Body.String(), -1) {
			paths = append(paths, strings.TrimPrefix(m[1], Origin))
		}
		return paths
	}
	if index := list("/sitemap.xml"); !slices.Equal(index, []string{"/sitemap-pages.xml"}) {
		t.Fatal(index)
	}
	paths := list("/sitemap-pages.xml")
	for _, p := range paths {
		if strings.Contains(p, ":") {
			t.Errorf("%s is in the sitemap of main pages", p)
		}
	}
	for n := range 114 {
		paths = append(paths, fmt.Sprintf("/%d:2", n+1), fmt.Sprintf("/id/%d:2", n+1))
	}
	seen := map[string]string{}
	for _, p := range paths {
		w := get(s, p)
		body := w.Body.String()
		if w.Code != http.StatusOK || strings.Count(body, "<h1") != 1 || heading.MatchString(body) {
			t.Errorf("%s: %d, %d headings, or an empty one", p, w.Code, strings.Count(body, "<h1"))
			continue
		}
		if strings.Contains(body, "map[") || strings.Contains(body, "%!") {
			t.Errorf("%s: a Go value is printed on the page", p)
		}
		lang := languages["en"]
		if p == "/id" || strings.HasPrefix(p, "/id/") {
			lang = languages["id"]
		}
		if !strings.Contains(body, `/about">`+lang.About+`</a>`) {
			t.Errorf("%s: no link to %s", p, lang.About)
		}
		if m := canonical.FindStringSubmatch(body); m == nil || m[1] != Origin+p {
			t.Errorf("%s: canonical %v", p, m)
		}
		for kind, re := range map[string]*regexp.Regexp{"title": title, "description": meta} {
			m := re.FindStringSubmatch(body)
			if m == nil || strings.Contains(m[1], "%!") {
				t.Errorf("%s: %s %v", p, kind, m)
			} else if other := seen[kind+m[1]]; other != "" {
				t.Errorf("%s and %s have the same %s: %s", p, other, kind, m[1])
			} else {
				seen[kind+m[1]] = p
			}
		}
		if m := graph.FindStringSubmatch(body); m != nil && !json.Valid([]byte(m[1])) {
			t.Errorf("%s: bad structured data: %s", p, m[1])
		} else if m == nil && regexp.MustCompile(`\d|learning/|tajweed|waqf`).MatchString(p) {
			t.Errorf("%s: no structured data", p)
		}
	}
	// The first ayah and its surah are the same page.
	if m := canonical.FindStringSubmatch(get(s, "/id/2:1").Body.String()); m == nil || m[1] != Origin+"/id/2" {
		t.Error(m)
	}
	for from, to := range map[string]string{"/2/": "/2", "/id/2:255/": "/id/2:255", "/learning/": "/learning"} {
		if w := get(s, from); w.Code != http.StatusMovedPermanently || w.Header().Get("Location") != to {
			t.Errorf("%s: %d %s", from, w.Code, w.Header().Get("Location"))
		}
	}
	if w := get(s, "/evil.example/"); w.Code != http.StatusNotFound {
		t.Errorf("a foreign name: %d %s", w.Code, w.Header().Get("Location"))
	}
	// A quoted translation is whole and unchanged.
	i, _ := s.release.Core.Index(quran.Key{Surah: 112, Ayah: 2})
	h := s.readerView(languages["id"], s.release.Core.Surahs[111], quran.Key{Surah: 112, Ayah: 2}, i, 604)
	if !strings.Contains(h.Description, "“"+s.release.Translations["id"].Ayat[i]+"”") {
		t.Error(h.Description)
	}
	// Both spellings of a name find its surah.
	for q, n := range map[string]int{"lahab": 111, "insyirah": 94, "al-baqarah": 2, "baqara": 2, "fatihah": 1} {
		if found := s.surahsNamed(languages["id"], q); len(found) != 1 || found[0].Number != n {
			t.Errorf("%s finds %v", q, found)
		}
	}
	// The waqf and tajweed pages: in the sitemap, their terms as data, and the same as plain text.
	for path, want := range map[string][]string{
		"/waqf":       {"Waqf Lazim", "Must stop"},
		"/id/waqf":    {"Waqaf Lazim", "Harus berhenti"},
		"/tajweed":    {"Qalqalah", "/tajweed/qalqalah"},
		"/id/tajweed": {"Qalqalah", "/id/tajweed/qalqalah"},
	} {
		body, md := get(s, path).Body.String(), get(s, path+".md")
		data := graph.FindStringSubmatch(body)
		if !slices.Contains(paths, path) || data == nil || !strings.Contains(data[1], "DefinedTermSet") || !strings.Contains(body, `href="`+Origin+path+`.md"`) {
			t.Errorf("%s: not in the sitemap, or without its data or plain text", path)
			continue
		}
		if md.Code != http.StatusOK || strings.Contains(md.Body.String(), "%!") || md.Header().Get("Link") != "<"+Origin+path+`>; rel="canonical"` {
			t.Errorf("%s.md: %d %v", path, md.Code, md.Header())
		}
		for _, x := range want {
			if !strings.Contains(data[1], x) || !strings.Contains(md.Body.String(), x) {
				t.Errorf("%s lacks %q in its data or plain text", path, x)
			}
		}
	}
	guide := get(s, "/llms.txt").Body.String()
	for _, want := range []string{"Tanzil", "not been checked", "/learning/iqra-1/", "/waqf.md", "/tajweed.md", "Waqf Lazim", strconv.Itoa(36)} {
		if !strings.Contains(guide, want) {
			t.Errorf("llms.txt lacks %q", want)
		}
	}
}
