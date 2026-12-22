package web

import (
	"fmt"
	"html/template"
	"net/http"
	"strings"

	"github.com/PradhaID/sajadah/internal/quran"
)

// sign is a mark printed above the text where a reader may stop, or at a sajdah or hizb quarter. Signs are named by the
// letters they are written with: what each tells the reader is for the lessons, which a teacher checks first.
type sign struct {
	char rune
	name map[string]string
	stop bool // a waqf sign, rather than a sajdah or hizb mark
}

var signs = []sign{
	{'\u06D6', map[string]string{"en": "Small ṣad-lam-ya", "id": "Shad-lam-ya kecil"}, true},
	{'\u06D7', map[string]string{"en": "Small qaf-lam-ya", "id": "Qaf-lam-ya kecil"}, true},
	{'\u06D8', map[string]string{"en": "Small mim", "id": "Mim kecil"}, true},
	{'\u06D9', map[string]string{"en": "Small lam-alif", "id": "Lam-alif kecil"}, true},
	{'\u06DA', map[string]string{"en": "Small jim", "id": "Jim kecil"}, true},
	{'\u06DB', map[string]string{"en": "Three dots", "id": "Tiga titik"}, true},
	{'\u06DC', map[string]string{"en": "Small sin", "id": "Sin kecil"}, true},
	{'\u06E9', map[string]string{"en": "Sajdah sign", "id": "Tanda sajdah"}, false},
	{'\u06DE', map[string]string{"en": "Hizb quarter sign", "id": "Tanda seperempat hizb"}, false},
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
				if strings.ContainsRune(string(text[starts[n]:starts[n+1]]), sg.char) {
					at := s.index.spots[i][n]
					all[sg.char] = append(all[sg.char], place{at.page, at.line, k, at.word})
				}
			}
		}
	}
	return all
}

type signView struct {
	Name, Code string
	Count      int
	Big        template.HTML
	Examples   []exampleView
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
	return func(w http.ResponseWriter, r *http.Request) {
		data, err := s.signViews(t, choices(r, t.Lang).Weight, all, false)
		if err != nil {
			http.Error(w, "internal error", http.StatusInternalServerError)
			return
		}
		s.show(w, r, "waqf.html", t, "/waqf", view{Title: t.Signs + " | " + t.Site, Description: t.SignsAbout, Data: data})
	}
}
