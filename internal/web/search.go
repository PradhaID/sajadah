package web

import (
	"cmp"
	"html/template"
	"net/http"
	"net/url"
	"slices"
	"strconv"
	"strings"
	"unicode"

	"github.com/PradhaID/sajadah/internal/quran"
)

// Search works on simplified copies of the texts. What readers see always comes from the untouched originals.

// token is a word of a text: where it stands in the original, and its simplified forms.
type token struct {
	start, end int // bytes in the original
	forms      []string
}

// latin maps the accented letters of the translations to plain ones.
var latin = func() map[rune]rune {
	m := map[rune]rune{}
	for plain, accented := range map[rune]string{'a': "āâáàä", 'i': "īîíìï", 'u': "ūûúùü", 'e': "éèêëē", 'o': "óòôöō", 'h': "ḥḫ", 't': "ṭ", 'd': "ḍḏ", 's': "ṣṡš", 'z': "ẓżẕ", 'g': "ġğ", 'n': "ñ", 'c': "ç"} {
		for _, r := range accented {
			m[r] = plain
		}
	}
	return m
}()

// latinTokens splits a translation into words. Footnote numbers and signs are left out; an apostrophe or a soft hyphen
// inside a word is skipped, so quran finds Qur’an.
func latinTokens(text string) []token {
	var out []token
	var word []byte
	start, end := 0, 0
	flush := func() {
		if len(word) > 0 {
			out = append(out, token{start, end, []string{string(word)}})
			word = nil
		}
	}
	for i, r := range text {
		size := len(string(r))
		r = unicode.ToLower(r)
		if p, ok := latin[r]; ok {
			r = p
		}
		switch {
		case r >= 'a' && r <= 'z':
			if len(word) == 0 {
				start = i
			}
			word, end = append(word, byte(r)), i+size
		case strings.ContainsRune("'’‘`ʿʾ\u00ad", r):
		default:
			flush()
		}
	}
	flush()
	return out
}

// arabicForms simplifies one Arabic word for comparison. The printed spelling often writes a long vowel as a small sign
// that people type as a letter or leave out, so a word has a form without those signs and one with letters for them.
func arabicForms(word []rune) []string {
	var short, long []rune
	for i, r := range word {
		switch r {
		case 'ا', 'أ', 'إ', 'آ', '\u0671':
			short, long = append(short, 'ا'), append(long, 'ا')
		case 'ى', 'ي', 'ی':
			short, long = append(short, 'ي'), append(long, 'ي')
		case 'ة', 'ه', 'ہ':
			short, long = append(short, 'ه'), append(long, 'ه')
		case 'ک':
			short, long = append(short, 'ك'), append(long, 'ك')
		case '\u0670': // small alef; directly after waw or alef maqsura it replaces that letter
			if i > 0 && (word[i-1] == 'و' || word[i-1] == 'ى') && len(long) > 0 {
				long = long[:len(long)-1]
			}
			long = append(long, 'ا')
		case '\u06E5':
			long = append(long, 'و')
		case '\u06E6', '\u06E7':
			long = append(long, 'ي')
		case 'ء', 'ؤ', 'ئ', '\u0640': // hamza is written in many ways; tatweel only stretches
		default:
			if r >= 'ب' && r <= 'و' {
				short, long = append(short, r), append(long, r)
			}
		}
	}
	if len(short) == 0 {
		return nil
	}
	if slices.Equal(short, long) {
		return []string{string(short)}
	}
	return []string{string(short), string(long)}
}

// spot is where a word is printed.
type spot struct{ page, line, word int }

type index struct {
	translations map[string][][]token
	arabic       [][]token // one token per printed word, some without forms
	spots        [][]spot
}

func newIndex(release *quran.Release) *index {
	core := release.Core
	x := &index{translations: map[string][][]token{}, arabic: make([][]token, quran.Ayat), spots: make([][]spot, quran.Ayat)}
	for lang, t := range release.Translations {
		for _, text := range t.Ayat {
			x.translations[lang] = append(x.translations[lang], latinTokens(text))
		}
	}
	for i := range core.Ayat {
		k := core.At(i)
		text := []rune(core.AyahText(k.Surah, k.Ayah))
		starts := append(quran.Words(text), len(text))
		for n := range len(starts) - 1 {
			x.arabic[i] = append(x.arabic[i], token{forms: arabicForms(text[starts[n]:starts[n+1]])})
		}
	}
	for page, lines := range core.Lines {
		drawn, err := release.Pages[quran.Weights[0]].Page(page + 1)
		if err != nil {
			continue // the page was checked when the release was opened
		}
		for n, line := range lines {
			for w, k := range release.LineAyat(line, len(drawn[n].Words)) {
				i, _ := core.Index(k)
				x.spots[i] = append(x.spots[i], spot{page + 1, n, w}) // in reading order; the last one is the ayah number
			}
		}
	}
	return x
}

type hit struct {
	ayah, rank int
	words      []int // tokens that match
}

// find returns the ayat that hold every word asked for, best first: the exact phrase, whole words, word beginnings,
// then words that hold it further inside, if inside is set.
func find(texts [][]token, asked [][]string, inside bool, same func(form, want string) bool) []hit {
	var hits []hit
	for i, tokens := range texts {
		h := hit{ayah: i}
		whole := make([]bool, len(tokens)*len(asked))
		for a, wants := range asked {
			best := 4
			for n, t := range tokens {
				rank := 4
				for _, form := range t.forms {
					for _, want := range wants {
						switch {
						case form == want || same != nil && same(form, want):
							rank = 1
							whole[a*len(tokens)+n] = true
						case strings.HasPrefix(form, want):
							rank = min(rank, 2)
						case inside && strings.Contains(form, want):
							rank = min(rank, 3)
						}
					}
				}
				if rank < 4 {
					h.words = append(h.words, n)
				}
				best = min(best, rank)
			}
			h.rank = max(h.rank, best)
		}
		if h.rank == 4 {
			continue
		}
		for n := 0; len(asked) > 1 && n+len(asked) <= len(tokens); n++ {
			phrase := true
			for a := range asked {
				phrase = phrase && whole[a*len(tokens)+n+a]
			}
			if phrase {
				h.rank = 0
			}
		}
		slices.Sort(h.words)
		h.words = slices.Compact(h.words)
		hits = append(hits, h)
	}
	slices.SortStableFunc(hits, func(a, b hit) int { return cmp.Compare(a.rank, b.rank) })
	return hits
}

func withoutAlef(s string) string { return strings.ReplaceAll(s, "ا", "") }

// search looks in the Arabic text or in the translations, first in the languages given. lang is "ar" for Arabic.
func (x *index) search(q string, langs ...string) (lang string, hits []hit) {
	var asked [][]string
	if strings.ContainsFunc(q, func(r rune) bool { return unicode.Is(unicode.Arabic, r) }) {
		for _, w := range strings.Fields(q) {
			if forms := arabicForms([]rune(w)); forms != nil {
				asked = append(asked, forms)
			}
		}
		if len(asked) == 0 || len(asked) == 1 && len([]rune(asked[0][0])) < 2 {
			return "ar", nil
		}
		asked = asked[:min(len(asked), 10)]
		if hits = find(x.arabic, asked, true, nil); hits == nil {
			// Some spellings differ only in their alefs.
			hits = find(x.arabic, asked, false, func(form, want string) bool {
				bare := withoutAlef(want)
				return len([]rune(bare)) > 1 && withoutAlef(form) == bare
			})
		}
		return "ar", hits
	}
	for _, t := range latinTokens(q) {
		asked = append(asked, t.forms)
	}
	if len(asked) == 0 || len(asked) == 1 && len(asked[0][0]) < 2 {
		return langs[0], nil
	}
	asked = asked[:min(len(asked), 10)]
	for _, lang := range langs {
		// Indonesian puts prefixes before a word: sabar is also in bersabar.
		if hits = find(x.translations[lang], asked, lang == "id" && len(asked[0][0]) > 2, nil); hits != nil {
			return lang, hits
		}
	}
	return langs[0], nil
}

// marked wraps the matching words. It changes nothing else in the text.
func marked(text string, tokens []token, words []int) template.HTML {
	var b strings.Builder
	at := 0
	for _, w := range words {
		t := tokens[w]
		b.WriteString(template.HTMLEscapeString(text[at:t.start]) + "<mark>" + template.HTMLEscapeString(text[t.start:t.end]) + "</mark>")
		at = t.end
	}
	b.WriteString(template.HTMLEscapeString(text[at:]))
	return template.HTML(b.String())
}

// A drawn line is much larger than its translation.
const resultsPerPage, linesPerPage = 30, 15

type resultView struct {
	Ayah    quran.Key
	Name    string
	Page    int
	Drawing template.HTML
	Lang    string
	Text    template.HTML
}

func (s *Server) search(t *Words) http.HandlerFunc {
	core := s.release.Core
	return func(w http.ResponseWriter, r *http.Request) {
		q := strings.TrimSpace(r.URL.Query().Get("q"))
		if long := []rune(q); len(long) > 100 {
			q = string(long[:100])
		}
		c := choices(r, t.Lang)
		first := c.Translation
		if first != "id" && first != "en" {
			first = t.Lang
		}
		other := map[string]string{"id": "en", "en": "id"}[first]
		lang, hits := s.index.search(q, first, other)
		shown := lang
		if lang == "ar" {
			shown = first
		}
		each := resultsPerPage
		if lang == "ar" {
			each = linesPerPage
		}
		last := max(1, (len(hits)+each-1)/each)
		page, _ := strconv.Atoi(r.URL.Query().Get("p"))
		page = min(max(page, 1), last)
		data := struct {
			Query              string
			Surahs             []surahView
			Total, Number, All int
			Results            []resultView
			Translation        *quran.Translation
			Next, Previous     string
			Prayer, PrayerCity string // a page of prayer times that answers the search
		}{Query: q, Total: len(hits), Number: page, All: last, Translation: s.release.Translations[shown]}
		if page == 1 {
			data.Prayer, data.PrayerCity, _ = prayerSearch(q)
			data.Surahs = s.surahsNamed(t, q)
		}
		address := func(n int) string {
			return t.Prefix + "/search?" + url.Values{"q": {q}, "p": {strconv.Itoa(n)}}.Encode()
		}
		if page < last {
			data.Next = address(page + 1)
		}
		if page > 1 {
			data.Previous = address(page - 1)
		}
		for _, h := range hits[(page-1)*each : min(len(hits), page*each)] {
			k := core.At(h.ayah)
			v := resultView{Ayah: k, Name: t.surah(core.Surahs[k.Surah-1]), Page: core.PageOf(h.ayah), Lang: shown}
			text := data.Translation.Ayat[h.ayah]
			if lang == "ar" {
				at := s.index.spots[h.ayah][h.words[0]]
				v.Page = at.page
				var words []int
				for _, n := range h.words {
					if p := s.index.spots[h.ayah][n]; p.page == at.page && p.line == at.line {
						words = append(words, p.word)
					}
				}
				drawing, err := s.drawLine(c.Weight, at.page, at.line, 0, words...)
				if err != nil {
					http.Error(w, "internal error", http.StatusInternalServerError)
					return
				}
				v.Drawing, v.Text = template.HTML(drawing), marked(text, nil, nil)
			} else {
				v.Text = marked(text, s.index.translations[lang][h.ayah], h.words)
			}
			data.Results = append(data.Results, v)
		}
		title := t.Search
		if q != "" {
			title = q + " | " + t.Search
		}
		s.show(w, r, "search.html", t, "/search", view{Title: title + " | " + t.Site, NoIndex: true, Query: "?" + url.Values{"q": {q}}.Encode(), Data: data})
	}
}

// surahsNamed returns surahs whose name is what was typed, or else holds it.
func (s *Server) surahsNamed(t *Words, q string) []surahView {
	var exact, part []surahView
	want := plain(q)
	arabic := arabicForms([]rune(strings.ReplaceAll(q, " ", "")))
	for _, su := range s.release.Core.Surahs {
		v, name := surahView{Surah: su, Page: s.release.Core.PageOf(su.Start)}, plain(su.Latin)
		local := plain(namesID[su.Number-1]) // sometimes another name: Al-Insyirah, Al-Lahab
		v.Latin = t.surah(su)
		if arabic != nil {
			for _, form := range arabicForms([]rune(strings.ReplaceAll(su.Arabic, " ", ""))) {
				if slices.Contains(arabic, form) || slices.Contains(arabic, strings.TrimPrefix(form, "ال")) {
					exact = append(exact, v)
					break
				}
			}
		} else if len(want) >= 2 && (name == want || strings.TrimPrefix(name, "al") == want || local == want || strings.TrimPrefix(local, "al") == want) {
			exact = append(exact, v)
		} else if len(want) >= 3 && (strings.Contains(name, want) || strings.Contains(local, want) || strings.Contains(plain(su.English), want) || strings.Contains(plain(su.Indonesian), want)) {
			part = append(part, v)
		}
	}
	if exact != nil {
		return exact
	}
	return part[:min(len(part), 6)]
}
