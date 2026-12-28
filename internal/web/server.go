// Package web serves the reader. Pages work without JavaScript; the script adds swiping, notes and last read.
package web

import (
	"bytes"
	"compress/gzip"
	"embed"
	"fmt"
	"html/template"
	"net/http"
	"net/url"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/PradhaID/sajadah/internal/quran"
)

//go:embed templates/*.html static
var files embed.FS

// Origin is the public address, used in links for search engines.
const Origin = "https://quran.pradha.id"

// Server answers all requests from a release held in memory.
type Server struct {
	release  *quran.Release
	shapes   map[string]map[int]string
	pages    *template.Template
	assets   map[string]asset
	mux      *http.ServeMux
	examples map[int][]place // by rule
	lines    map[int]int     // printed lines that hold each rule
	index    *index
	version  string // changes with the content and with how a page is written
	share    *shareImages
	counts   string
	now      func() time.Time // for prayer times; tests set it
	fits     sync.Map         // quran.Key: whether its share image can show it
}

type asset struct {
	kind string
	data []byte
	url  string
}

// New prepares a server for a release.
func New(release *quran.Release) (*Server, error) {
	var counts []string
	for _, su := range release.Core.Surahs {
		counts = append(counts, strconv.Itoa(su.Ayat))
	}
	for _, t := range release.All {
		if !slices.Contains(allowed["translation"], t.ID) {
			allowed["translation"] = append(allowed["translation"], t.ID)
		}
	}
	s := &Server{release: release, shapes: map[string]map[int]string{}, assets: map[string]asset{}, mux: http.NewServeMux(), share: newShareImages(), counts: strings.Join(counts, ","), now: time.Now}
	for weight, file := range release.Pages {
		s.shapes[weight] = makeShapes(file.Outlines)
	}
	// The Madina font (DigitalKhatt, SIL OFL 1.1, the same file as content/sources/fonts/madina.woff2) sets single
	// letters in reading drills. Quran text is never set in a font: it is drawn from pre-shaped glyphs.
	font, err := files.ReadFile("static/madina.woff2")
	if err != nil {
		return nil, err
	}
	s.assets["madina.woff2"] = asset{"font/woff2", font, "/static/" + quran.Hash(font)[:12] + "/madina.woff2"}
	pattern, err := files.ReadFile("static/pattern.svg")
	if err != nil {
		return nil, err
	}
	s.assets["pattern.svg"] = asset{"image/svg+xml", pattern, "/static/" + quran.Hash(pattern)[:12] + "/pattern.svg"}
	for name, kind := range map[string]string{"app.css": "text/css; charset=utf-8", "reader.js": "text/javascript; charset=utf-8", "prayer.js": "text/javascript; charset=utf-8", "icon.svg": "image/svg+xml"} {
		data, err := files.ReadFile("static/" + name)
		if err != nil {
			return nil, err
		}
		if name == "app.css" {
			data = append(data, s.ruleColours()...)
			data = fmt.Appendf(data, "@font-face{font-family:Madina;src:url(%s) format(\"woff2\");font-display:swap}\n", s.assets["madina.woff2"].url)
			data = fmt.Appendf(data, ":root{--pattern:url(%s)}\n", s.assets["pattern.svg"].url)
		}
		s.assets[name] = asset{kind, data, "/static/" + quran.Hash(data)[:12] + "/" + name}
	}
	s.pages, err = template.New("").Funcs(template.FuncMap{
		"asset": func(name string) string { return s.assets[name].url },
		"plus":  func(a, b int) int { return a + b },
	}).ParseFS(files, "templates/*.html")
	if err != nil {
		return nil, err
	}
	// Old copies of a page are kept for a year, so its address must change with anything that changes it.
	var sample bytes.Buffer
	for _, lang := range []string{"en", "id"} {
		for _, weight := range quran.Weights {
			for _, n := range []int{1, 2, 50} {
				p, err := s.page(languages[lang], weight, "both", n)
				if err != nil {
					return nil, err
				}
				if err := s.pages.ExecuteTemplate(&sample, "page", p); err != nil {
					return nil, err
				}
			}
		}
	}
	// Share images are kept as long, at addresses with the same version. What they are drawn from counts, not
	// the drawn pixels: processors round differently, and every server must have the same version.
	rows, _ := s.shareRows(quran.Key{Surah: 1, Ayah: 1})
	if _, err := s.drawShare(rows); err != nil {
		return nil, err
	}
	sample.WriteString(shareSource)
	for _, name := range []string{"static/share-ground.png", "static/share-logo.png"} {
		b, err := files.ReadFile(name)
		if err != nil {
			return nil, err
		}
		sample.Write(b)
	}
	s.version = release.Version + "-" + quran.Hash(sample.Bytes())[:12]
	s.index = newIndex(release)
	texts, err := readInfo()
	if err != nil {
		return nil, err
	}
	if err := s.findExamples(); err != nil {
		return nil, err
	}
	for _, w := range languages {
		s.learningRoutes(w, texts[w.Lang])
		s.mux.HandleFunc("GET "+w.Prefix+"/search", s.search(w))
		s.mux.HandleFunc("GET "+w.Prefix+"/tajweed", s.guide(w))
		s.mux.HandleFunc("GET "+w.Prefix+"/waqf", s.waqf(w))
		s.mux.HandleFunc("GET "+w.Prefix+"/tajweed.md", s.guidePlain(w))
		s.mux.HandleFunc("GET "+w.Prefix+"/waqf.md", s.waqfPlain(w))
		s.mux.HandleFunc("GET "+w.Prefix+"/notes", func(rw http.ResponseWriter, r *http.Request) {
			s.show(rw, r, "notes.html", w, "/notes", view{Title: w.Notes + " | " + w.Site, Description: w.NotesAbout, NoIndex: true})
		})
		s.mux.HandleFunc("GET "+w.Prefix+"/calendar", func(rw http.ResponseWriter, r *http.Request) {
			s.show(rw, r, "calendar.html", w, "/calendar", view{Title: w.Calendar + " | " + w.Site, Description: w.CalendarAbout})
		})
		s.mux.HandleFunc("GET "+w.Prefix+"/prayer-times", s.prayerTimes(w))
		s.mux.HandleFunc("GET "+w.Prefix+"/prayer-times/{city}", s.prayerCity(w))
		s.mux.HandleFunc("GET "+w.Prefix+"/tajweed/{rule}", s.rule(w))
		s.mux.HandleFunc("GET "+w.Prefix+"/{$}", s.home(w))
		s.mux.HandleFunc("GET "+w.Prefix+"/{ref}", s.reader(w))
		s.mux.HandleFunc("GET "+w.Prefix+"/go", s.find(w))
		s.mux.HandleFunc("GET /_page/{version}/"+w.Lang+"/{weight}/{translation}/{page}", s.fragment(w))
	}
	s.mux.HandleFunc("GET /id", s.home(languages["id"]))
	s.mux.HandleFunc("POST /settings", s.settings)
	s.mux.HandleFunc("GET /static/{hash}/{name}", s.static)
	// Browsers and old bookmarks ask for icons at fixed addresses; the old site kept them under /img/favicon.
	for _, path := range []string{"/favicon.ico", "/img/favicon/favicon.ico"} {
		s.mux.HandleFunc("GET "+path, s.file("favicon.ico", "image/x-icon"))
	}
	for path, name := range map[string]string{
		"/apple-touch-icon.png": "apple-touch-icon.png", "/img/favicon/apple-touch-icon.png": "apple-touch-icon.png",
		"/img/favicon/favicon-96x96.png": "favicon-96x96.png", "/img/favicon/favicon.svg": "icon.svg",
		"/img/favicon/web-app-manifest-192x192.png": "icon-192.png", "/img/favicon/web-app-manifest-512x512.png": "icon-512.png",
	} {
		kind := "image/png"
		if strings.HasSuffix(name, ".svg") {
			kind = "image/svg+xml"
		}
		s.mux.HandleFunc("GET "+path, s.file(name, kind))
	}
	// Phones that added the old site to the home screen read its manifest at this address.
	for _, path := range []string{"/img/favicon/site.webmanifest", "/manifest.webmanifest"} {
		s.mux.HandleFunc("GET "+path, s.file("site.webmanifest", "application/manifest+json"))
	}
	// A load balancer can ask whether the content opened.
	s.shareRoutes()
	s.packRoutes()
	s.mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Cache-Control", "no-store")
		fmt.Fprintln(w, s.release.Version)
	})
	s.mux.HandleFunc("GET /robots.txt", func(w http.ResponseWriter, r *http.Request) {
		send(w, r, http.StatusOK, "text/plain; charset=utf-8", []byte("# AI assistants may read, quote and link to every page. Start at "+Origin+"/llms.txt\nUser-agent: *\nContent-Signal: search=yes, ai-input=yes\nDisallow: /_page/\n\nSitemap: "+Origin+"/sitemap.xml\n"))
	})
	s.searchRoutes()
	s.mux.HandleFunc("GET /", func(w http.ResponseWriter, r *http.Request) { s.notFound(w, r) })
	return s, nil
}

func (s *Server) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	h := w.Header()
	h.Set("Content-Security-Policy", "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self'; font-src 'self'; connect-src 'self'; manifest-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'")
	h.Set("Permissions-Policy", "geolocation=(self), camera=(), microphone=()") // location: prayer times, in the browser only
	h.Set("X-Content-Type-Options", "nosniff")
	h.Set("Referrer-Policy", "strict-origin-when-cross-origin")
	s.mux.ServeHTTP(w, r)
}

// ruleColours writes the reviewed colour choices from the page pack as CSS.
func (s *Server) ruleColours() []byte {
	var b []byte
	file := s.release.Pages[quran.Weights[0]]
	for n := range file.Colours {
		b = fmt.Appendf(b, ".r%d{--rule:light-dark(%s,%s)}", n, file.Colours[n], file.Dark[n])
	}
	return b
}

// choice holds a reader's settings, kept in cookies so that the first drawing is already right.
type choice struct{ Weight, Theme, Tajweed, Translation string }

var allowed = map[string][]string{
	"weight": {"bold", "light"}, "theme": {"auto", "light", "dark"}, "tajweed": {"on", "off"}, "translation": {"id", "en", "both", "none"}, // and each translation's id, added by New
}

// shown names the translations a choice shows: one by its id, the standard one of a language, both standard ones, or none.
func (s *Server) shown(choice string) []*quran.Translation {
	switch choice {
	case "id", "en":
		return []*quran.Translation{s.release.Translations[choice]}
	case "both":
		return s.release.All
	}
	for _, t := range s.release.All {
		if t.ID == choice {
			return []*quran.Translation{t}
		}
	}
	return nil
}

// translationChoice is one translation in the settings, with a short label: its name without the language.
type translationChoice struct{ ID, Label string }

// choiceGroup is the translations of one language; the page's own language comes first.
type choiceGroup struct {
	Lang, Title string
	Items       []translationChoice
}

func choices(r *http.Request, lang string) choice {
	get := func(name, standard string) string {
		if c, err := r.Cookie(name); err == nil && slices.Contains(allowed[name], c.Value) {
			return c.Value
		}
		return standard
	}
	// The translation is chosen for each language, so the English site starts in English whatever the Indonesian one shows.
	translation := lang
	if c, err := r.Cookie("translation_" + lang); err == nil && slices.Contains(allowed["translation"], c.Value) {
		translation = c.Value
	} else if lang == "id" {
		translation = get("translation", lang) // chosen before the choice was kept per language
	}
	return choice{get("weight", "bold"), get("theme", "auto"), get("tajweed", "on"), translation}
}

var ownPath = regexp.MustCompile(`^/(id/?)?(\d{1,3}(:\d{1,3})?|[a-z][a-z0-9-]*(/[a-z0-9-]+){0,2}(\?[A-Za-z0-9%+=&._~*-]*)?)?$`)

func (s *Server) settings(w http.ResponseWriter, r *http.Request) {
	r.Body = http.MaxBytesReader(w, r.Body, 4096)
	if err := r.ParseForm(); err != nil {
		http.Error(w, "bad request", http.StatusBadRequest)
		return
	}
	back := r.PostForm.Get("back")
	if !ownPath.MatchString(back) {
		back = "/"
	}
	lang := "en"
	if back == "/id" || strings.HasPrefix(back, "/id/") {
		lang = "id"
	}
	for name, values := range allowed {
		if v := r.PostForm.Get(name); slices.Contains(values, v) {
			cookie := name
			if name == "translation" {
				cookie += "_" + lang
			}
			http.SetCookie(w, &http.Cookie{Name: cookie, Value: v, Path: "/", MaxAge: 400 * 24 * 3600, HttpOnly: true, SameSite: http.SameSiteLaxMode})
		}
	}
	http.Redirect(w, r, back, http.StatusSeeOther)
}

// view is what every full page needs.
type view struct {
	*Words
	Choice             choice
	Title, Description string
	Path, OtherPath    string
	Canonical          string         // the main address of the same content, without the language, when it is not the path
	Crumbs             []link         // the pages above this one and itself, for search engines
	Subject            map[string]any // what the page holds, for search engines (schema.org)
	Graph              any
	Main, OtherMain    string // the canonical addresses in both languages
	Default            string // the English one, for other languages
	Status             int
	NoIndex            bool
	Query              string // part of the address after the path
	Data               any
	Rules              []ruleView
	Release            string
	Plain              string // the address of the same content as plain text, for AI assistants
	Image              string // the share image's address, from the site root
	Choices            []choiceGroup
	Section            string // the first part of the path, e.g. learning; home for /; marks the sidebar link
}

type ruleView struct {
	Class      int
	Name, Slug string
}

func (s *Server) show(w http.ResponseWriter, r *http.Request, name string, t *Words, path string, v view) {
	v.Words, v.Choice, v.Release = t, choices(r, t.Lang), s.version
	if c := v.Choice.Translation; c == "id" || c == "en" {
		v.Choice.Translation = s.release.Translations[c].ID // the same pages, under the name the settings show
	}
	langs := []string{"id", "en"}
	if t.Lang == "en" {
		langs = []string{"en", "id"}
	}
	for _, lang := range langs {
		g := choiceGroup{Lang: lang, Title: map[string]string{"id": "Indonesia", "en": "English"}[lang]}
		for _, tr := range s.release.All {
			if tr.Language == lang {
				_, label, _ := strings.Cut(tr.Name, " - ")
				g.Items = append(g.Items, translationChoice{tr.ID, label})
			}
		}
		v.Choices = append(v.Choices, g)
	}
	if v.Section, _, _ = strings.Cut(strings.TrimPrefix(path, "/"), "/"); v.Section == "" {
		v.Section = "home"
	}
	v.Path, v.OtherPath = t.Prefix+path, t.OtherPrefix+path
	if v.Path == "" {
		v.Path = "/"
	}
	if v.OtherPath == "" {
		v.OtherPath = "/"
	}
	v.Path, v.OtherPath = v.Path+v.Query, v.OtherPath+v.Query
	v.describe(path)
	for i, rule := range s.release.Core.Rules {
		v.Rules = append(v.Rules, ruleView{i + 1, t.Rules[rule], slugOf(rule)})
	}
	var b bytes.Buffer
	if err := s.pages.ExecuteTemplate(&b, name, v); err != nil {
		http.Error(w, "internal error", http.StatusInternalServerError)
		return
	}
	w.Header().Set("Vary", "Cookie")
	w.Header().Set("Cache-Control", "private, no-cache")
	send(w, r, max(v.Status, http.StatusOK), "text/html; charset=utf-8", b.Bytes())
}

func (s *Server) notFound(w http.ResponseWriter, r *http.Request) {
	// A slash at the end is a common slip in links.
	if p := strings.TrimSuffix(r.URL.Path, "/"); p != r.URL.Path && p != "" && ownPath.MatchString(p) {
		http.Redirect(w, r, p, http.StatusMovedPermanently)
		return
	}
	t := languages["en"]
	if strings.HasPrefix(r.URL.Path, "/id/") {
		t = languages["id"]
	}
	s.show(w, r, "missing.html", t, "", view{Title: t.NotFound + " | " + t.Site, Status: http.StatusNotFound})
}

type juzView struct {
	Number int
	Start  quran.Key
	Name   string
	Page   int
}

type surahView struct {
	quran.Surah
	Page int
}

func (s *Server) home(t *Words) http.HandlerFunc {
	core := s.release.Core
	var data struct {
		Surahs       []surahView
		Juz          []juzView
		Credits      []quran.Credit
		Translations []*quran.Translation
		Notice       string
	}
	for _, su := range core.Surahs {
		v := surahView{Surah: su, Page: core.PageOf(su.Start)}
		v.Latin = t.surah(su)
		data.Surahs = append(data.Surahs, v)
	}
	for n, i := range core.Juz {
		k := core.At(i)
		data.Juz = append(data.Juz, juzView{n + 1, k, t.surah(core.Surahs[k.Surah-1]), core.PageOf(i)})
	}
	data.Credits, data.Notice = core.Credits, core.Text.Notice
	data.Translations = s.release.All
	return func(w http.ResponseWriter, r *http.Request) {
		s.show(w, r, "home.html", t, "", view{Title: t.Site + ": " + t.Tagline, Description: t.HomeAbout, Data: data})
	}
}

// parseRef reads "2" or "2:255". It accepts only the usual way of writing numbers, so each ayah has one address.
func parseRef(core *quran.Core, ref string) (k quran.Key, i int, ok bool) {
	first, second, both := strings.Cut(ref, ":")
	k.Ayah = 1
	var err1, err2 error
	k.Surah, err1 = strconv.Atoi(first)
	if both {
		k.Ayah, err2 = strconv.Atoi(second)
	}
	if err1 != nil || err2 != nil || strconv.Itoa(k.Surah) != first || both && strconv.Itoa(k.Ayah) != second {
		return k, 0, false
	}
	i, ok = core.Index(k)
	return k, i, ok
}

type ayahView struct {
	Key          quran.Key
	Arabic       string
	Translations []translated
}

type translated struct{ Lang, Text, Notes string }

type pageView struct {
	*Words
	Number, Juz  int
	First        quran.Key
	Name         string
	Drawing      template.HTML
	Ayat         []ayahView
	Translations []*quran.Translation
	Reviewed     bool
}

func (s *Server) page(t *Words, weight, translation string, n int) (*pageView, error) {
	core := s.release.Core
	name := func(surah int) string { return strconv.Itoa(surah) + ". " + t.surah(core.Surahs[surah-1]) }
	drawing, err := s.drawPage(weight, n, name)
	if err != nil {
		return nil, err
	}
	from, to := core.PageAyat(n)
	k := core.At(from)
	p := &pageView{Words: t, Number: n, Juz: core.JuzOf(from), First: k, Name: t.surah(core.Surahs[k.Surah-1]), Drawing: template.HTML(drawing), Reviewed: core.Reviewed}
	p.Translations = s.shown(translation)
	for i := from; i < to; i++ {
		k := core.At(i)
		a := ayahView{Key: k, Arabic: core.AyahText(k.Surah, k.Ayah)}
		for _, tr := range p.Translations {
			a.Translations = append(a.Translations, translated{tr.Language, tr.Ayat[i], tr.Notes[i]})
		}
		p.Ayat = append(p.Ayat, a)
	}
	return p, nil
}

func (s *Server) reader(t *Words) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		core := s.release.Core
		ref, plain := strings.CutSuffix(r.PathValue("ref"), ".md")
		k, i, ok := parseRef(core, ref)
		if !ok {
			s.notFound(w, r)
			return
		}
		if plain {
			s.plain(w, r, t, k, i, strings.Contains(ref, ":"))
			return
		}
		c := choices(r, t.Lang)
		p, err := s.page(t, c.Weight, c.Translation, core.PageOf(i))
		if err != nil {
			http.Error(w, "internal error", http.StatusInternalServerError)
			return
		}
		data := struct {
			*pageView
			Ayah           quran.Key
			Next, Previous string
			Last           int
			Counts         string // ayat in each surah, for the place of an ayah in its surah
			Heading        string
			Own            *ayahView // the ayah the address names, shown above its page; none for a whole surah
			OwnDrawing     template.HTML
		}{pageView: p, Ayah: k, Last: quran.Pages, Counts: s.counts}
		if p.Number < quran.Pages {
			data.Next = t.Prefix + "/" + core.At(core.Pages[p.Number]).String() + "#mushaf"
		}
		if p.Number > 1 {
			data.Previous = t.Prefix + "/" + core.At(core.Pages[p.Number-2]).String() + "#mushaf"
		}
		if k.Ayah > 1 {
			from, _ := core.PageAyat(p.Number)
			drawing, err := s.drawAyah(c.Weight, k)
			if err != nil {
				http.Error(w, "internal error", http.StatusInternalServerError)
				return
			}
			data.Own, data.OwnDrawing = &p.Ayat[i-from], template.HTML(drawing)
		}
		su := core.Surahs[k.Surah-1]
		v := s.readerView(t, su, k, i, p.Number)
		data.Heading = v.heading // before data is copied into the view
		v.Data, v.Image = data, s.shareAddress(k)
		s.show(w, r, "reader.html", t, "/"+ref, v.view)
	}
}

// fragment sends one page for the script. Its address holds everything it depends on, so it can be kept forever.
// Any other version is a page opened before a release, or on a server not updated yet: it gets the current text.
func (s *Server) fragment(t *Words) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		n, err := strconv.Atoi(r.PathValue("page"))
		weight, translation := r.PathValue("weight"), r.PathValue("translation")
		if err != nil || n < 1 || n > quran.Pages ||
			!slices.Contains(allowed["weight"], weight) || !slices.Contains(allowed["translation"], translation) {
			http.Error(w, "not found", http.StatusNotFound)
			return
		}
		p, err := s.page(t, weight, translation, n)
		var b bytes.Buffer
		if err == nil {
			err = s.pages.ExecuteTemplate(&b, "page", p)
		}
		if err != nil {
			http.Error(w, "internal error", http.StatusInternalServerError)
			return
		}
		s.keep(w, r)
		w.Header().Set("X-Robots-Tag", "noindex")
		send(w, r, http.StatusOK, "text/html; charset=utf-8", b.Bytes())
	}
}

// keep lets a page or share image be stored for a year, but only at an address with the current version.
func (s *Server) keep(w http.ResponseWriter, r *http.Request) {
	if r.PathValue("version") != s.version {
		w.Header().Set("Cache-Control", "no-store")
		return
	}
	w.Header().Set("Cache-Control", "public, max-age=31536000, immutable")
}

// find opens what a reader typed: 2, 2:255, "page 50" or "juz 3". Anything else is searched for.
func (s *Server) find(t *Words) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		core := s.release.Core
		q := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("q")))
		target, part := "", ""
		number := func(prefixes ...string) int {
			for _, p := range prefixes {
				if rest, ok := strings.CutPrefix(q, p); ok {
					if n, err := strconv.Atoi(strings.TrimSpace(rest)); err == nil {
						return n
					}
				}
			}
			return 0
		}
		if _, _, ok := parseRef(core, strings.ReplaceAll(q, " ", "")); ok {
			target = strings.ReplaceAll(q, " ", "")
		} else if n := number("page", "halaman", "hal.", "hal", "p"); n >= 1 && n <= quran.Pages {
			target, part = core.At(core.Pages[n-1]).String(), "#mushaf" // the page, not the ayah shown above it
		} else if n := number("juz"); n >= 1 && n <= len(core.Juz) {
			target, part = core.At(core.Juz[n-1]).String(), "#mushaf"
		}
		if path, _, sure := prayerSearch(q); target == "" && sure {
			http.Redirect(w, r, t.Prefix+path, http.StatusSeeOther)
			return
		}
		if target == "" {
			http.Redirect(w, r, t.Prefix+"/search?"+url.Values{"q": {r.URL.Query().Get("q")}}.Encode(), http.StatusSeeOther)
			return
		}
		http.Redirect(w, r, t.Prefix+"/"+url.PathEscape(target)+part, http.StatusSeeOther)
	}
}

// plain reduces a surah name so that Al-Faatiha, Al-Fatihah and alfatiha are found alike. Never used on Quran text.
func plain(name string) string {
	name = strings.NewReplacer("ee", "i", "oo", "u").Replace(strings.ToLower(name))
	var b []byte
	for _, r := range name {
		if r >= 'a' && r <= 'z' && (len(b) == 0 || b[len(b)-1] != byte(r)) {
			b = append(b, byte(r))
		}
	}
	return strings.TrimSuffix(string(b), "h")
}

func (s *Server) static(w http.ResponseWriter, r *http.Request) {
	a, ok := s.assets[r.PathValue("name")]
	if !ok || a.url != r.URL.Path {
		http.Error(w, "not found", http.StatusNotFound)
		return
	}
	w.Header().Set("Cache-Control", "public, max-age=31536000, immutable")
	send(w, r, http.StatusOK, a.kind, a.data)
}

var zippers = sync.Pool{New: func() any { z, _ := gzip.NewWriterLevel(nil, 6); return z }}

func send(w http.ResponseWriter, r *http.Request, status int, kind string, data []byte) {
	h := w.Header()
	h.Set("Content-Type", kind)
	h.Add("Vary", "Accept-Encoding")
	if strings.Contains(r.Header.Get("Accept-Encoding"), "gzip") {
		var b bytes.Buffer
		z := zippers.Get().(*gzip.Writer)
		z.Reset(&b)
		z.Write(data) // writing to memory cannot fail
		z.Close()
		zippers.Put(z)
		h.Set("Content-Encoding", "gzip")
		data = b.Bytes()
	}
	h.Set("Content-Length", strconv.Itoa(len(data)))
	w.WriteHeader(status)
	if r.Method != http.MethodHead {
		w.Write(data)
	}
}

// file serves a fixed file from static, cached for a day because its address never changes.
func (s *Server) file(name, kind string) http.HandlerFunc {
	b, err := files.ReadFile("static/" + name)
	if err != nil {
		panic(err)
	}
	return func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", kind)
		w.Header().Set("Cache-Control", "public, max-age=86400")
		w.Write(b)
	}
}

// meaningOf gives the meaning of a surah's name in the page's language.
func meaningOf(t *Words, su quran.Surah) string {
	if t.Lang == "id" {
		return su.Indonesian
	}
	return su.English
}
