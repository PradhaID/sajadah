package web

import (
	"fmt"
	"html/template"
	"net/http"
	"slices"
	"strings"

	"github.com/PradhaID/sajadah/internal/quran"
)

// The tajweed guide shows what the data holds: each rule, its colour, how often it is marked, and examples. It explains
// no rule: explanations are lessons, and a teacher must check them first.

func slugOf(rule string) string { return strings.ReplaceAll(rule, "_", "-") }

type ruleInfo struct {
	ruleView
	Colour, Dark string
	Marks, Lines int
	Others       []ruleView // with the same colour
	Lessons      []link
}

func (s *Server) ruleInfo(t *Words, rule int) ruleInfo {
	core, colours := s.release.Core, s.release.Pages[quran.Weights[0]]
	name := core.Rules[rule-1]
	r := ruleInfo{ruleView: ruleView{rule, t.Rules[name], slugOf(name)}, Colour: colours.Colours[rule], Dark: colours.Dark[rule], Lines: s.lines[rule]}
	for _, marks := range core.Tajweed {
		for _, m := range marks {
			if m.Rule == rule-1 {
				r.Marks++
			}
		}
	}
	for other, n := range core.Rules {
		if other+1 != rule && colours.Colours[other+1] == r.Colour {
			r.Others = append(r.Others, ruleView{other + 1, t.Rules[n], slugOf(n)})
		}
	}
	for _, level := range s.release.Lessons {
		for _, l := range level.Lessons {
			if slices.Contains(l.Rules, name) {
				r.Lessons = append(r.Lessons, link{t.Prefix + "/learning/" + level.Slug + "/" + l.Slug, l.Title[t.Lang]})
			}
		}
	}
	return r
}

func (s *Server) guide(t *Words) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		// Rules are grouped by colour, in the order the colours first appear.
		var groups [][]ruleInfo
		seen := map[string]int{}
		for rule := 1; rule <= len(s.release.Core.Rules); rule++ {
			info := s.ruleInfo(t, rule)
			n, ok := seen[info.Colour]
			if !ok {
				n, seen[info.Colour] = len(groups), len(groups)
				groups = append(groups, nil)
			}
			groups[n] = append(groups[n], info)
		}
		s.show(w, r, "guide.html", t, "/tajweed", view{Title: t.Guide + " | " + t.Site, Description: t.GuideAbout, Data: groups})
	}
}

func (s *Server) rule(t *Words) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		rule := slices.IndexFunc(s.release.Core.Rules, func(n string) bool { return slugOf(n) == r.PathValue("rule") }) + 1
		if rule == 0 {
			s.notFound(w, r)
			return
		}
		data := struct {
			ruleInfo
			Examples []exampleView
		}{ruleInfo: s.ruleInfo(t, rule)}
		weight := choices(r, t.Lang).Weight
		for _, p := range s.examples[rule] {
			drawing, err := s.drawLine(weight, p.page, p.line, rule)
			if err != nil {
				http.Error(w, "internal error", http.StatusInternalServerError)
				return
			}
			data.Examples = append(data.Examples, exampleView{p.ayah, p.page, template.HTML(drawing)})
		}
		s.show(w, r, "rule.html", t, "/tajweed/"+data.Slug, view{
			Title:       data.Name + ": " + t.RuleTitle + " | " + t.Site,
			Description: fmt.Sprintf(t.RuleAbout, data.Name, data.Marks, data.Lines, len(data.Examples)),
			Crumbs:      []link{{"/tajweed", t.Guide}, {"/tajweed/" + data.Slug, data.Name}},
			Data:        data,
		})
	}
}
