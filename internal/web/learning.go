package web

import (
	_ "embed"
	"encoding/json"
	"fmt"
	"html/template"
	"maps"
	"net/http"
	"slices"

	"github.com/PradhaID/sajadah/internal/quran"
)

//go:embed info.json
var infoFile []byte

// info is a plain page of text, such as About.
type info struct {
	Title, Intro string
	Sections     []struct {
		Title, Text string
		Items       []string
	}
}

// place is a printed line that holds a rule.
type place struct {
	page, line int
	ayah       quran.Key
	word       int // on the line
}

// A rule page shows all examples, a lesson every second one.
const examplesPerRule = 8

// findExamples picks lines for each rule used by a lesson, spread evenly over the Quran. The marks decide, not this code.
func (s *Server) findExamples() error {
	s.examples, s.lines = map[int][]place{}, map[int]int{}
	all := map[int][]place{}
	for page := 1; page <= quran.Pages; page++ {
		lines, err := s.release.Pages[quran.Weights[0]].Page(page)
		if err != nil {
			return err
		}
		for n, line := range lines {
			names := s.release.LineAyat(s.release.Core.Lines[page-1][n], len(line.Words))
			if names == nil {
				continue
			}
			found := map[int]bool{}
			for w, word := range line.Words {
				for i := 3; i < len(word); i += 4 {
					if rule := word[i]; rule > 0 && !found[rule] {
						found[rule] = true
						all[rule] = append(all[rule], place{page, n, names[w], w})
					}
				}
			}
		}
	}
	for rule := range s.release.Core.Rules {
		places := all[rule+1]
		if len(places) < examplesPerRule {
			return fmt.Errorf("the rule %s has only %d examples", s.release.Core.Rules[rule], len(places))
		}
		for i := range examplesPerRule {
			s.examples[rule+1] = append(s.examples[rule+1], places[(2*i+1)*len(places)/(2*examplesPerRule)])
		}
		s.lines[rule+1] = len(places)
	}
	return nil
}

func (s *Server) learningRoutes(t *Words, pages map[string]info) {
	for name, page := range pages {
		s.mux.HandleFunc("GET "+t.Prefix+"/"+name, func(w http.ResponseWriter, r *http.Request) {
			about := page.Intro
			if name != "about" && len(page.Sections) > 0 { // the others start with a date, or with nothing
				about = page.Sections[0].Text
			}
			s.show(w, r, "info.html", t, "/"+name, view{Title: page.Title + " | " + t.Site, Description: about, Data: struct {
				info
				Contact, Sources bool
				Credits          []quran.Credit
				Translations     []*quran.Translation
				Notice           string
			}{page, name == "contact", name == "about", s.release.Core.Credits, s.release.All, s.release.Core.Text.Notice}})
		})
	}
	s.mux.HandleFunc("GET "+t.Prefix+"/learning", func(w http.ResponseWriter, r *http.Request) {
		s.show(w, r, "learning.html", t, "/learning", view{Title: t.LearnTitle + " | " + t.Site, Description: t.LearnAbout, Data: s.release.Lessons})
	})
	s.mux.HandleFunc("GET "+t.Prefix+"/learning/{level}", func(w http.ResponseWriter, r *http.Request) {
		for _, level := range s.release.Lessons {
			if level.Slug == r.PathValue("level") {
				http.Redirect(w, r, t.Prefix+"/learning/"+level.Slug+"/"+level.Lessons[0].Slug, http.StatusFound)
				return
			}
		}
		s.notFound(w, r)
	})
	s.mux.HandleFunc("GET "+t.Prefix+"/learning/{level}/{lesson}", s.lesson(t))
}

type exampleView struct {
	Ayah    quran.Key
	Page    int
	Drawing template.HTML
}

type exampleGroup struct {
	Rule     ruleView
	Examples []exampleView
}

type link struct{ Path, Title string }

func (s *Server) lesson(t *Words) http.HandlerFunc {
	type entry struct {
		level          quran.Level
		lesson         quran.Lesson
		number         int
		next, previous *link
	}
	lessons, last, places := map[string]*entry{}, (*entry)(nil), s.signPlaces()
	for _, level := range s.release.Lessons {
		for n, l := range level.Lessons {
			e := &entry{level: level, lesson: l, number: n + 1}
			path := "/learning/" + level.Slug + "/" + l.Slug
			if last != nil {
				last.next = &link{t.Prefix + path, l.Title[t.Lang]}
				e.previous = &link{t.Prefix + "/learning/" + last.level.Slug + "/" + last.lesson.Slug, last.lesson.Title[t.Lang]}
			}
			lessons[path], last = e, e
		}
	}
	return func(w http.ResponseWriter, r *http.Request) {
		path := "/learning/" + r.PathValue("level") + "/" + r.PathValue("lesson")
		e := lessons[path]
		if e == nil {
			s.notFound(w, r)
			return
		}
		data := struct {
			Level, Lesson  string
			Number         int
			Groups         []exampleGroup
			Explain        []string
			Credits        []quran.Credit
			Translated     bool // some of this language's text is translated from the other language's sources
			Signs          []signView
			Drills         []quran.Drill
			Next, Previous *link
		}{Level: e.level.Title[t.Lang], Lesson: e.lesson.Title[t.Lang], Number: e.number, Next: e.next, Previous: e.previous}
		seen := map[string]bool{}
		for _, x := range e.lesson.Explain {
			data.Explain = append(data.Explain, map[string]string{"id": x.ID, "en": x.EN}[t.Lang])
			data.Translated = data.Translated || x.Translated == t.Lang
			for _, c := range x.Credits {
				if !seen[c.URL] {
					seen[c.URL] = true
					data.Credits = append(data.Credits, c)
				}
			}
		}
		data.Drills = e.lesson.Drills
		weight := choices(r, t.Lang).Weight
		if e.lesson.Signs {
			var err error
			if data.Signs, err = s.signViews(t, weight, places, true); err != nil {
				http.Error(w, "internal error", http.StatusInternalServerError)
				return
			}
		}
		for _, name := range e.lesson.Rules {
			rule := slices.Index(s.release.Core.Rules, name) + 1
			g := exampleGroup{Rule: ruleView{rule, t.Rules[name], slugOf(name)}}
			for n, p := range s.examples[rule] {
				if n%2 == 0 {
					continue
				}
				drawing, err := s.drawLine(weight, p.page, p.line, rule)
				if err != nil {
					http.Error(w, "internal error", http.StatusInternalServerError)
					return
				}
				g.Examples = append(g.Examples, exampleView{p.ayah, p.page, template.HTML(drawing)})
			}
			data.Groups = append(data.Groups, g)
		}
		v := view{Title: data.Lesson + " | " + data.Level + " | " + t.Site, Description: data.Lesson + ". " + e.level.About[t.Lang] + ".", Data: data}
		v.Crumbs = []link{{"/learning", t.Learn}, {path, data.Lesson}}
		if len(data.Explain) > 0 {
			v.Subject = map[string]any{"@type": "LearningResource", "name": data.Lesson, "educationalLevel": data.Level, "learningResourceType": "Lesson",
				"license": "https://creativecommons.org/licenses/by-sa/4.0/", "isBasedOn": slices.Sorted(maps.Keys(seen))}
		}
		s.show(w, r, "lesson.html", t, path, v)
	}
}

func readInfo() (map[string]map[string]info, error) {
	var pages map[string]map[string]info
	return pages, json.Unmarshal(infoFile, &pages)
}
