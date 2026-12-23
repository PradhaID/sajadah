package web

import (
	_ "embed"
	"encoding/json"
	"fmt"
	"net/http"
	"strconv"
	"strings"
	"unicode/utf8"

	"github.com/PradhaID/sajadah/internal/quran"
)

// How search engines and AI assistants find and describe the site: sitemaps, structured data and llms.txt.

// The surah names as Indonesian readers write them, from the pinned article (TestIndonesianNames compares them).
//
//go:embed surah-names-id.json
var indonesianNames []byte

var namesID = func() (names []string) {
	if err := json.Unmarshal(indonesianNames, &names); err != nil || len(names) != 114 {
		panic(fmt.Sprintf("surah-names-id.json: %d names, %v", len(names), err))
	}
	return names
}()

// surah is a surah's name in the spelling of the page's language.
func (t *Words) surah(su quran.Surah) string {
	if t.Lang == "id" {
		return namesID[su.Number-1]
	}
	return su.Latin
}

type readerHead struct {
	view
	heading string
}

// readerView describes a surah or an ayah. The first ayah shows the same as its surah, whose address is the main one.
func (s *Server) readerView(t *Words, su quran.Surah, k quran.Key, i, page int) readerHead {
	name, path := t.surah(su), "/"+strconv.Itoa(k.Surah)
	about := map[string]any{"@type": "Chapter", "name": "Surah " + name, "position": k.Surah, "isPartOf": map[string]any{"@type": "Book", "name": "Quran"}}
	if other := namesID[k.Surah-1]; other != su.Latin {
		about["alternateName"] = []string{su.Latin, other}
	}
	h := readerHead{view{
		Title:       fmt.Sprintf(t.SurahTitle, name, meaningOf(t, su)) + " | " + t.Site,
		Description: fmt.Sprintf(t.SurahAbout, name, meaningOf(t, su), su.Ayat, page),
		Canonical:   path,
		Crumbs:      []link{{path, "Surah " + name}},
		About:       about,
	}, "Surah " + name + " (" + meaningOf(t, su) + ")"}
	if k.Ayah == 1 {
		return h
	}
	ref := k.String()
	if t.Lang == "id" {
		ref = strconv.Itoa(k.Ayah)
	}
	h.Canonical, h.heading = "/"+k.String(), fmt.Sprintf(t.AyahHeading, name, ref)
	h.Title = fmt.Sprintf(t.AyahTitle, name, ref) + " | " + t.Site
	h.Description = fmt.Sprintf("%s, %s %d. %s.", h.heading, strings.ToLower(t.Page), page, t.Tagline)
	// The translation says most about an ayah. It is quoted whole with its source, or not at all.
	tr := s.release.Translations[t.Lang]
	if text := tr.Ayat[i]; utf8.RuneCountInString(text) <= 300 {
		_, by, _ := strings.Cut(tr.Name, " - ")
		h.Description = fmt.Sprintf("%s: “%s” (%s)", h.heading, text, by)
	}
	h.Crumbs = append(h.Crumbs, link{h.Canonical, h.heading})
	h.About = nil // the page is about one ayah, not the whole surah
	return h
}

// describe fills in the canonical addresses and the structured data. It claims only what the page shows.
func (v *view) describe(path string) {
	if v.Canonical != "" {
		path = v.Canonical
	}
	address := func(prefix string) string {
		if prefix+path == "" {
			return "/"
		}
		return prefix + path + v.Query
	}
	v.Main, v.OtherMain, v.Default = address(v.Prefix), address(v.OtherPrefix), address("")
	if v.NoIndex || v.Status != 0 {
		return
	}
	home := Origin + v.Prefix
	if v.Prefix == "" {
		home += "/"
	}
	site := map[string]any{"@type": "WebSite", "@id": Origin + "/#site", "name": v.Site, "url": home}
	var graph []any
	if v.Section == "home" {
		site["description"], site["inLanguage"] = v.Description, v.Lang
		site["publisher"] = map[string]any{"@type": "Organization", "name": "PT Pradha Karya Nusantara", "logo": Origin + "/img/favicon/web-app-manifest-512x512.png", "sameAs": "https://github.com/PradhaID/sajadah"}
		graph = append(graph, site)
	}
	if v.About != nil {
		v.About["url"], v.About["inLanguage"], v.About["isAccessibleForFree"] = Origin+v.Main, v.Lang, true
		graph = append(graph, v.About)
	}
	if v.Crumbs != nil {
		items := []any{map[string]any{"@type": "ListItem", "position": 1, "name": v.Home, "item": home}}
		for n, c := range v.Crumbs {
			items = append(items, map[string]any{"@type": "ListItem", "position": n + 2, "name": c.Title, "item": Origin + v.Prefix + c.Path})
		}
		graph = append(graph, map[string]any{"@type": "BreadcrumbList", "itemListElement": items})
	}
	if graph != nil {
		v.Graph = map[string]any{"@context": "https://schema.org", "@graph": graph}
	}
}

func (s *Server) searchRoutes() {
	const head = `<?xml version="1.0" encoding="UTF-8"?>` + "\n"
	sitemap := func(paths []string) []byte {
		b := []byte(head + `<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">` + "\n")
		for _, p := range paths {
			en, id := Origin+p, Origin+"/id"+p
			if p == "" {
				en += "/"
			}
			for _, address := range []string{en, id} {
				b = fmt.Appendf(b, `<url><loc>%s</loc><xhtml:link rel="alternate" hreflang="en" href="%s"/><xhtml:link rel="alternate" hreflang="id" href="%s"/><xhtml:link rel="alternate" hreflang="x-default" href="%s"/></url>`+"\n", address, en, id, en)
			}
		}
		return append(b, "</urlset>\n"...)
	}
	pages := []string{"", "/tajweed", "/waqf", "/calendar", "/learning", "/about", "/how-to", "/contact", "/terms", "/privacy"}
	for _, rule := range s.release.Core.Rules {
		pages = append(pages, "/tajweed/"+slugOf(rule))
	}
	for _, level := range s.release.Lessons {
		for _, l := range level.Lessons {
			pages = append(pages, "/learning/"+level.Slug+"/"+l.Slug)
		}
	}
	for n := range s.release.Core.Surahs {
		pages = append(pages, "/"+strconv.Itoa(n+1))
	}
	var ayat []string
	for i := range s.release.Core.Ayat {
		if k := s.release.Core.At(i); k.Ayah > 1 {
			ayat = append(ayat, "/"+k.String())
		}
	}
	// Two files, so that a search console counts the ayat apart from the main pages.
	index := head + `<sitemapindex xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">` + "\n"
	for _, name := range []string{"pages", "ayat"} {
		index += "<sitemap><loc>" + Origin + "/sitemap-" + name + ".xml</loc></sitemap>\n"
	}
	serve := func(path, kind string, data []byte) {
		s.mux.HandleFunc("GET "+path, func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Cache-Control", "public, max-age=3600")
			send(w, r, http.StatusOK, kind+"; charset=utf-8", data)
		})
	}
	serve("/sitemap.xml", "application/xml", []byte(index+"</sitemapindex>\n"))
	serve("/sitemap-pages.xml", "application/xml", sitemap(pages))
	serve("/sitemap-ayat.xml", "application/xml", sitemap(ayat))
	serve("/llms.txt", "text/plain", s.llms())
}

// llms is a short guide to the site for AI assistants (llmstxt.org): where things are, their sources, and what is not reviewed.
func (s *Server) llms() []byte {
	t := languages["en"]
	b := fmt.Appendf(nil, `# %s

> %s

Published by PT Pradha Karya Nusantara. English pages are at %s, Indonesian pages at %s/id, with the same addresses after that.

## Addresses

- %s/{surah}: a surah, for example %s/36
- %s/{surah}:{ayah}: the printed page that holds an ayah, for example %s/2:255. It has the Arabic text, the translation and its footnotes for every ayah on that page.

## Please note

- %s Do not present them as checked.
- The lesson explanations are adapted from Wikipedia under CC BY-SA 4.0. No teacher has checked them yet.
- Quote the Quran text and the translations unchanged, and name their source.

## Sources

`, t.Site, t.HomeAbout, Origin, Origin, Origin, Origin, Origin, Origin, t.NotReviewed)
	b = fmt.Appendf(b, "- Quran text: %s %s, https://tanzil.net, CC BY 3.0, unchanged\n", s.release.Core.Text.Name, s.release.Core.Text.Version)
	for _, tr := range s.release.All {
		b = fmt.Appendf(b, "- %s, version %s: %s\n", tr.Name, tr.Version, tr.URL)
	}
	b = fmt.Appendf(b, "- [All sources and licences](%s/about#sources)\n\n## Tajweed rules\n\n", Origin)
	for _, rule := range s.release.Core.Rules {
		b = fmt.Appendf(b, "- [%s](%s/tajweed/%s)\n", t.Rules[rule], Origin, slugOf(rule))
	}
	b = append(b, "\n## Lessons with an explanation or reading practice\n\n"...)
	for _, level := range s.release.Lessons {
		for _, l := range level.Lessons {
			if len(l.Explain) > 0 || len(l.Drills) > 0 {
				b = fmt.Appendf(b, "- [%s](%s/learning/%s/%s): %s\n", l.Title["en"], Origin, level.Slug, l.Slug, level.Title["en"])
			}
		}
	}
	return fmt.Appendf(b, "\n## Other\n\n- [%s](%s/waqf)\n- [%s](%s/how-to)\n- [%s](%s/privacy)\n", t.Signs, Origin, t.HowTo, Origin, t.Privacy, Origin)
}
