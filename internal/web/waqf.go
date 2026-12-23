package web

import (
	_ "embed"
	"encoding/json"
	"fmt"
	"html/template"
	"net/http"
	"slices"
	"strings"

	"github.com/PradhaID/sajadah/internal/quran"
)

// The explanations of the signs, shared with the app: TestWaqfText keeps mobile/lib/content/waqf_text.dart equal to it.
//
//go:embed waqf.json
var waqfJSON []byte

type signText struct {
	Code   rune
	Mark   string // the letters it is written with
	Advice string // stop, rather-stop, either, rather-go, go, pause or same: its colour, as of a traffic light
	Name   map[string]string
	Text   map[string]string
	Label  map[string]string // instead of the advice's own words
	Note   map[string]string
}

var waqfText = func() (t struct {
	Intro, MoreTitle, MoreAbout, KindsTitle map[string]string
	Advice                                  map[string]map[string]string
	Signs, More, Kinds                      []signText
}) {
	if err := json.Unmarshal(waqfJSON, &t); err != nil {
		panic(err)
	}
	return t
}()

// sign is a mark printed above the text where a reader may stop, or at a sajdah or hizb quarter.
type sign struct {
	char rune
	name map[string]string // by the letters it is written with
	stop bool              // a waqf sign, rather than a sajdah or hizb mark
}

// The waqf signs go from stop to continue, as in waqf.json.
var signs = []sign{
	{'\u06D8', map[string]string{"en": "Small mim", "id": "Mim kecil"}, true},
	{'\u06D7', map[string]string{"en": "Small qaf-lam-ya", "id": "Qaf-lam-ya kecil"}, true},
	{'\u06DA', map[string]string{"en": "Small jim", "id": "Jim kecil"}, true},
	{'\u06DB', map[string]string{"en": "Three dots", "id": "Tiga titik"}, true},
	{'\u06D6', map[string]string{"en": "Small ṣad-lam-ya", "id": "Shad-lam-ya kecil"}, true},
	{'\u06D9', map[string]string{"en": "Small lam-alif", "id": "Lam-alif kecil"}, true},
	{'\u06DC', map[string]string{"en": "Small sin", "id": "Sin kecil"}, true},
	{'\u06E9', map[string]string{"en": "Sajdah sign", "id": "Tanda sajdah"}, false},
	{'\u06DE', map[string]string{"en": "Hizb quarter sign", "id": "Tanda seperempat hizb"}, false},
}

// in tells whether a word carries the sign. A small sin on a letter (2:245, 7:69) is about that letter, not a stop: the
// text writes stop signs after a space.
func (sg sign) in(word string) bool {
	if sg.char == '\u06DC' {
		return strings.Contains(word, " "+string(sg.char))
	}
	return strings.ContainsRune(word, sg.char)
}

const signExamples = 2

// signPlaces finds the printed words that carry each sign, spread over the Quran.
func (s *Server) signPlaces() map[rune][]place {
	core, all := s.release.Core, map[rune][]place{}
	for i := range core.Ayat {
		k := core.At(i)
		text := []rune(core.AyahText(k.Surah, k.Ayah))
		starts := append(quran.Words(text), len(text))
		for n := range len(starts) - 1 {
			for _, sg := range signs {
				if sg.in(string(text[starts[n]:starts[n+1]])) {
					at := s.index.spots[i][n]
					all[sg.char] = append(all[sg.char], place{at.page, at.line, k, at.word})
				}
			}
		}
	}
	return all
}

// waqfView is a sign's explanation in one language.
type waqfView struct{ Title, Mark, Advice, Label, Text, Note string }

func (t *Words) waqf(x signText) waqfView {
	label := x.Label
	if label == nil {
		label = waqfText.Advice[x.Advice]
	}
	return waqfView{x.Name[t.Lang], x.Mark, x.Advice, label[t.Lang], x.Text[t.Lang], x.Note[t.Lang]}
}

type signView struct {
	Name, Code string
	Letters    string // the sign by the letters it is written with, when Name says more
	waqfView
	Count    int
	Big      template.HTML
	Examples []exampleView
}

// signViews draws each sign with its examples from the text: every sign, or only the waqf signs.
func (s *Server) signViews(t *Words, weight string, all map[rune][]place, stopsOnly bool) ([]signView, error) {
	var data []signView
	for _, sg := range signs {
		if stopsOnly && !sg.stop {
			continue
		}
		places := all[sg.char]
		v := signView{Name: sg.name[t.Lang], Code: fmt.Sprintf("%U", sg.char), Count: len(places)}
		for _, x := range waqfText.Signs {
			if x.Code == sg.char {
				v.waqfView, v.Letters = t.waqf(x), v.Name
				v.Name = v.Title
			}
		}
		for i := range min(signExamples, len(places)) {
			p := places[(2*i+1)*len(places)/(2*signExamples)]
			drawing, err := s.drawLine(weight, p.page, p.line, 0, p.word)
			if err == nil && i == 0 {
				var big []byte
				if big, err = s.drawWord(weight, p.page, p.line, p.word); err == nil {
					v.Big = template.HTML(big)
				}
			}
			if err != nil {
				return nil, err
			}
			v.Examples = append(v.Examples, exampleView{p.ayah, p.page, template.HTML(drawing)})
		}
		data = append(data, v)
	}
	return data, nil
}

func (s *Server) waqf(t *Words) http.HandlerFunc {
	all := s.signPlaces()
	var terms []any
	for _, x := range slices.Concat(waqfText.Signs, waqfText.More, waqfText.Kinds) {
		v := t.waqf(x)
		term := map[string]any{"@type": "DefinedTerm", "name": v.Title, "description": v.Text}
		if v.Mark != "" {
			term["termCode"], term["description"] = v.Mark, v.Label+". "+v.Text
		}
		if x.Code != 0 {
			term["url"] = fmt.Sprintf("%s%s/waqf#%U", Origin, t.Prefix, x.Code)
		}
		terms = append(terms, term)
	}
	return func(w http.ResponseWriter, r *http.Request) {
		data, err := s.signViews(t, choices(r, t.Lang).Weight, all, false)
		if err != nil {
			http.Error(w, "internal error", http.StatusInternalServerError)
			return
		}
		page := struct {
			Intro, MoreTitle, MoreAbout, KindsTitle string
			Signs                                   []signView
			More, Kinds                             []waqfView
		}{waqfText.Intro[t.Lang], waqfText.MoreTitle[t.Lang], waqfText.MoreAbout[t.Lang], waqfText.KindsTitle[t.Lang], data, nil, nil}
		for _, x := range waqfText.More {
			page.More = append(page.More, t.waqf(x))
		}
		for _, x := range waqfText.Kinds {
			page.Kinds = append(page.Kinds, t.waqf(x))
		}
		s.show(w, r, "waqf.html", t, "/waqf", view{
			Title:       t.SignsTitle + " | " + t.Site,
			Description: t.SignsAbout,
			Plain:       t.Prefix + "/waqf.md",
			Crumbs:      []link{{"/waqf", t.Signs}},
			Subject:     map[string]any{"@type": "DefinedTermSet", "name": t.Signs, "description": waqfText.Intro[t.Lang], "hasDefinedTerm": terms},
			Data:        page,
		})
	}
}

// waqfPlain is the page as plain text, for AI assistants.
func (s *Server) waqfPlain(t *Words) http.HandlerFunc {
	b := fmt.Appendf(nil, "# %s\n\n%s\n\n%s\n\n## %s\n\n", t.SignsTitle, waqfText.Intro[t.Lang], t.SignsNote, t.Signs)
	all := s.signPlaces()
	for _, x := range waqfText.Signs {
		v := t.waqf(x)
		b = fmt.Appendf(b, "- %s **%s** (%U, %d %s): **%s.** %s", v.Mark, v.Title, x.Code, len(all[x.Code]), t.Times, v.Label, v.Text)
		if v.Note != "" {
			b = append(b, " "+v.Note...)
		}
		b = append(b, '\n')
	}
	b = fmt.Appendf(b, "\n## %s\n\n%s\n\n", waqfText.MoreTitle[t.Lang], waqfText.MoreAbout[t.Lang])
	for _, x := range waqfText.More {
		v := t.waqf(x)
		b = fmt.Appendf(b, "- %s **%s**: **%s.** %s\n", v.Mark, v.Title, v.Label, v.Text)
	}
	b = fmt.Appendf(b, "\n## %s\n\n", waqfText.KindsTitle[t.Lang])
	for _, x := range waqfText.Kinds {
		v := t.waqf(x)
		b = fmt.Appendf(b, "- **%s**: %s\n", v.Title, v.Text)
	}
	return plainPage(t.Prefix+"/waqf", b)
}
