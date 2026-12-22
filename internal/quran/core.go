package quran

import (
	"encoding/json"
	"fmt"
	"strings"
)

// Core is the content of the core pack: text, structure, printed lines and tajweed.
// Ayat are numbered from 0 in the order of the Quran. Positions count code points in Ayat[i].
type Core struct {
	Format   int      `json:"format"`
	Text     TextInfo `json:"text"`
	Reviewed bool     `json:"tajweed_reviewed"`
	Credits  []Credit `json:"credits"`
	Surahs   []Surah  `json:"surahs"`
	Ayat     []string `json:"ayat"`    // exactly as in the source, with the basmala inside ayah 1
	Basmala  []int    `json:"basmala"` // per surah: length of the basmala and its space at the start of ayah 1, or 0
	Pages    []int    `json:"pages"`   // first ayah of each page
	Juz      []int    `json:"juz"`
	Quarters []int    `json:"hizb_quarters"`
	Sajdas   []Sajda  `json:"sajdas"`
	Lines    [][]Line `json:"lines"`
	Rules    []string `json:"rules"`
	Tajweed  [][]Mark `json:"tajweed"`
}

// TextInfo ties every position in the pack to one exact text.
type TextInfo struct {
	Name    string `json:"name"`
	Version string `json:"version"`
	SHA256  string `json:"sha256"`
	Notice  string `json:"notice"`
}

// Credit names a source whose licence asks for it.
type Credit struct {
	Name    string `json:"name"`
	Version string `json:"version"`
	URL     string `json:"url"`
	Licence string `json:"licence"`
}

// Line is one printed line: a surah heading ("S2"), a basmala ("B2") or the first word on the line, as
// [surah, ayah, word]. Words count from 0 without the basmala; a number equal to the word count is the ayah number.
type Line struct {
	Kind              byte // 'S', 'B' or 'T' for text
	Surah, Ayah, Word int
}

// MarshalJSON writes the short form described at Line.
func (l Line) MarshalJSON() ([]byte, error) {
	if l.Kind == 'T' {
		return json.Marshal([3]int{l.Surah, l.Ayah, l.Word})
	}
	return json.Marshal(fmt.Sprintf("%c%d", l.Kind, l.Surah))
}

// UnmarshalJSON reads the short form described at Line.
func (l *Line) UnmarshalJSON(data []byte) error {
	if data[0] == '"' {
		_, err := fmt.Sscanf(string(data), "\"%c%d\"", &l.Kind, &l.Surah)
		if err == nil && l.Kind != 'S' && l.Kind != 'B' {
			err = fmt.Errorf("unknown line %s", data)
		}
		return err
	}
	var v []int
	if err := json.Unmarshal(data, &v); err != nil {
		return err
	}
	if len(v) != 3 {
		return fmt.Errorf("a line needs 3 numbers, got %d", len(v))
	}
	*l = Line{'T', v[0], v[1], v[2]}
	return nil
}

// Words splits an ayah at its spaces, keeping a waqf or saktah sign with the word before it.
// It returns the position where each word starts.
func Words(text []rune) []int {
	starts := []int{0}
	for i, r := range text {
		if r == ' ' && i+1 < len(text) && (text[i+1] < '\u06D6' || text[i+1] > '\u06DC') {
			starts = append(starts, i+1)
		}
	}
	return starts
}

// Build turns the pinned sources into the core content, and runs every check.
func Build(src *Sources) (*Core, []Finding, error) {
	raw := src.Files["sources/quran-uthmani-1.1.txt"]
	now, notice, err := ParseText(raw)
	if err != nil {
		return nil, nil, err
	}
	old, _, err := ParseText(src.Files["sources/quran-uthmani-1.0.2.txt"])
	if err != nil {
		return nil, nil, err
	}
	m, err := parseMeta(src.Files["sources/quran-data.xml"])
	if err != nil {
		return nil, nil, err
	}
	meanings, err := parseMeanings(src.Files["sources/surah-names-id-wikipedia-30156706.wikitext"])
	if err != nil {
		return nil, nil, err
	}
	core := &Core{Format: 1, Rules: Rules}
	for _, s := range src.List {
		if s.Path == "sources/quran-uthmani-1.1.txt" {
			core.Text = TextInfo{s.Name, s.Version, s.SHA256, notice}
		}
		if s.URL != "" && !strings.HasPrefix(s.Path, translationFolder) { // each translation pack credits itself
			core.Credits = append(core.Credits, Credit{s.Name, s.Version, s.URL, s.Licence})
		}
	}
	index := map[Key]int{}
	for i, v := range now {
		index[v.Key] = i
		core.Ayat = append(core.Ayat, v.Text)
	}
	for _, s := range m.Suras {
		core.Surahs = append(core.Surahs, Surah{s.Index, s.Ayas, s.Start, s.Name, s.TName, s.EName, meanings[s.Index-1].meaning, s.Type, s.Order})
		if meanings[s.Index-1].ayat != s.Ayas {
			return nil, nil, fmt.Errorf("surah %d: Wikipedia counts %d ayat, the metadata %d", s.Index, meanings[s.Index-1].ayat, s.Ayas)
		}
		length := 0
		if first, ok := index[Key{s.Index, 1}]; ok && s.Index != 1 && s.Index != 9 {
			starts := Words([]rune(core.Ayat[first]))
			if len(starts) < 5 {
				return nil, nil, fmt.Errorf("surah %d: no basmala found", s.Index)
			}
			length = starts[4]
		}
		core.Basmala = append(core.Basmala, length)
	}
	for _, part := range []struct {
		name  string
		from  []mark
		to    *[]int
		count int
	}{{"page", m.Pages, &core.Pages, Pages}, {"juz", m.Juz, &core.Juz, 30}, {"hizb quarter", m.Hizb, &core.Quarters, 240}} {
		if len(part.from) != part.count {
			return nil, nil, fmt.Errorf("%d %ss, expected %d", len(part.from), part.name, part.count)
		}
		for n, p := range part.from {
			i, ok := index[Key{p.Sura, p.Aya}]
			if !ok || p.Index != n+1 || n > 0 && i <= (*part.to)[n-1] {
				return nil, nil, fmt.Errorf("%s %d starts at an impossible place", part.name, n+1)
			}
			*part.to = append(*part.to, i)
		}
	}
	for _, s := range m.Sajdas {
		i, ok := index[Key{s.Sura, s.Aya}]
		if !ok {
			return nil, nil, fmt.Errorf("sajda in unknown ayah %d:%d", s.Sura, s.Aya)
		}
		core.Sajdas = append(core.Sajdas, Sajda{i, s.Type})
	}
	if err := json.Unmarshal(src.Files["layout/lines.json"], &core.Lines); err != nil {
		return nil, nil, fmt.Errorf("lines.json: %w", err)
	}
	var findings []Finding
	if core.Tajweed, findings, err = remapTajweed(src.Files["sources/tajweed-cpfair.json"], old, now); err != nil {
		return nil, nil, err
	}
	return core, findings, core.Check(raw)
}

// Check verifies finished content. source is the pinned text file, or nil when it is not at hand, as in the app.
func (c *Core) Check(source []byte) error {
	if len(c.Surahs) != Surahs || len(c.Ayat) != Ayat || len(c.Pages) != Pages || len(c.Lines) != Pages {
		return fmt.Errorf("%d surahs, %d ayat, %d pages, %d pages of lines", len(c.Surahs), len(c.Ayat), len(c.Pages), len(c.Lines))
	}
	if len(c.Basmala) != Surahs || len(c.Tajweed) != Ayat {
		return fmt.Errorf("basmala or tajweed is incomplete")
	}
	if source != nil {
		// The text written back out must be the first part of the source file, byte for byte.
		var b strings.Builder
		for _, s := range c.Surahs {
			for a := 0; a < s.Ayat; a++ {
				fmt.Fprintf(&b, "%d|%d|%s\n", s.Number, a+1, c.Ayat[s.Start+a])
			}
		}
		if Hash(source) != c.Text.SHA256 || !strings.HasPrefix(string(source), b.String()) {
			return fmt.Errorf("the text is not identical to its source")
		}
	}
	next := 0
	opening := c.Ayat[0]
	for n, s := range c.Surahs {
		if s.Number != n+1 || s.Start != next || s.Ayat < 1 {
			return fmt.Errorf("surah %d does not follow the one before it", n+1)
		}
		next += s.Ayat
		if has := s.Number != 1 && s.Number != 9; has != (c.Basmala[n] > 0) {
			return fmt.Errorf("surah %d: wrong basmala", s.Number)
		} else if has {
			// Surahs 95 and 97 write a shadda on the first letter; everything else is the same as 1:1.
			got := string([]rune(c.Ayat[s.Start])[:c.Basmala[n]-1])
			if got != opening && !((s.Number == 95 || s.Number == 97) && strings.Replace(got, "\u0651", "", 1) == opening) {
				return fmt.Errorf("surah %d: unexpected basmala", s.Number)
			}
		}
	}
	if next != Ayat {
		return fmt.Errorf("surahs hold %d ayat", next)
	}
	for i, marks := range c.Tajweed {
		size := len([]rune(c.Ayat[i]))
		for _, m := range marks {
			if m.Rule < 0 || m.Rule >= len(c.Rules) || m.Start < 0 || m.Start >= m.End || m.End > size {
				return fmt.Errorf("ayah index %d: a tajweed mark lies outside the ayah", i)
			}
		}
	}
	return c.checkLines()
}

func (c *Core) checkLines() error {
	last := Line{'T', 1, 1, -1}
	headings, basmalas := 0, 0
	for p, page := range c.Lines {
		if want := 15; len(page) != want && !(p < 2 && len(page) == 8) {
			return fmt.Errorf("page %d has %d lines", p+1, len(page))
		}
		first := -1
		for _, l := range page {
			if l.Kind == 'S' {
				if headings++; l.Surah != headings {
					return fmt.Errorf("page %d: heading of surah %d out of order", p+1, l.Surah)
				}
				continue
			}
			if l.Kind == 'B' {
				basmalas++
				continue
			}
			if l.Surah < 1 || l.Surah > Surahs || l.Ayah < 1 || l.Ayah > c.Surahs[l.Surah-1].Ayat {
				return fmt.Errorf("page %d: line in unknown ayah %d:%d", p+1, l.Surah, l.Ayah)
			}
			i := c.Surahs[l.Surah-1].Start + l.Ayah - 1
			text := []rune(c.Ayat[i])
			if l.Ayah == 1 {
				text = text[c.Basmala[l.Surah-1]:]
			}
			if l.Word < 0 || l.Word > len(Words(text)) {
				return fmt.Errorf("page %d: line starts at word %d of %d:%d", p+1, l.Word, l.Surah, l.Ayah)
			}
			a, b := Key{last.Surah, last.Ayah}, Key{l.Surah, l.Ayah}
			if !a.Less(b) && !(a == b && last.Word < l.Word) {
				return fmt.Errorf("page %d: lines are out of order at %v", p+1, b)
			}
			last = l
			if first < 0 {
				first = i
				if l.Word != 0 || i != c.Pages[p] {
					return fmt.Errorf("page %d starts at %v word %d, not where the metadata says", p+1, b, l.Word)
				}
			}
		}
	}
	if headings != Surahs || basmalas != Surahs-2 {
		return fmt.Errorf("%d surah headings and %d basmalas in the lines", headings, basmalas)
	}
	return nil
}
