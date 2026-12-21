package quran

import (
	"bytes"
	"encoding/json"
	"fmt"
	"maps"
	"regexp"
	"slices"
	"strconv"
)

// Weights are the two forms of the Quran text a reader can choose.
var Weights = []string{"bold", "light"}

// Drawings holds the 604 printed pages of one weight as placed glyphs. It holds no text.
type Drawings struct {
	Format   int           `json:"format"`
	Weight   string        `json:"weight"`
	Core     string        `json:"core_sha256"`  // content hash of the core pack these pages were drawn from
	Width    int           `json:"width"`        // of a full line, in font units
	Colours  []string      `json:"colours"`      // by rule number: 0 is plain text, n is rule n-1 of the core pack
	Dark     []string      `json:"colours_dark"` // the same for a dark background
	Outlines map[int][]int `json:"outlines"`     // 0 move, 1 line, 2 quadratic, 3 cubic, 4 close; each with its points
	Pages    [][]DrawnLine `json:"pages"`
}

// DrawnLine is a surah heading, or words in reading order. A word is [glyph, x, y, rule, ...]; x is the distance from
// the glyph before it on the line. Scale widens or narrows the finished line; Left is its left edge.
type DrawnLine struct {
	Heading     int
	Scale, Left float64
	Words       [][]int
}

// MarshalJSON writes a heading as its surah number and a line as [scale, left, words].
func (l DrawnLine) MarshalJSON() ([]byte, error) {
	if l.Heading > 0 {
		return json.Marshal(l.Heading)
	}
	return json.Marshal([]any{l.Scale, l.Left, l.Words})
}

// UnmarshalJSON reads the form written by MarshalJSON.
func (l *DrawnLine) UnmarshalJSON(data []byte) error {
	*l = DrawnLine{}
	if data[0] != '[' {
		return json.Unmarshal(data, &l.Heading)
	}
	parts := []any{&l.Scale, &l.Left, &l.Words}
	if err := json.Unmarshal(data, &parts); err != nil {
		return err
	}
	if len(parts) != 3 {
		return fmt.Errorf("a drawn line needs 3 parts, got %d", len(parts))
	}
	return nil
}

// drawingsHead is the first line of a page pack.
type drawingsHead struct {
	Format  int      `json:"format"`
	Weight  string   `json:"weight"`
	Core    string   `json:"core_sha256"`
	Width   int      `json:"width"`
	Colours []string `json:"colours"`
	Dark    []string `json:"colours_dark"`
	Pages   int      `json:"pages"`
	Glyphs  []int    `json:"glyphs"`
}

// EncodeLines writes a page pack: one JSON value per line. First a head, then every page, then the outline of each
// glyph in the order of the head's list. A phone can so read one page and its shapes without reading the rest.
func (d *Drawings) EncodeLines() ([]byte, error) {
	glyphs := slices.Sorted(maps.Keys(d.Outlines))
	values := []any{drawingsHead{d.Format, d.Weight, d.Core, d.Width, d.Colours, d.Dark, len(d.Pages), glyphs}}
	for _, page := range d.Pages {
		values = append(values, page)
	}
	for _, g := range glyphs {
		values = append(values, d.Outlines[g])
	}
	var out bytes.Buffer
	for _, v := range values {
		line, err := Encode(v) // ends with a line break
		if err != nil {
			return nil, err
		}
		out.Write(line)
	}
	return out.Bytes(), nil
}

// DecodeLines reads a page pack written by EncodeLines. Call Check afterwards.
func DecodeLines(data []byte) (*Drawings, error) {
	lines := bytes.Split(bytes.TrimSuffix(data, []byte("\n")), []byte("\n"))
	var h drawingsHead
	if err := json.Unmarshal(lines[0], &h); err != nil {
		return nil, err
	}
	if h.Pages < 0 || len(lines) != 1+h.Pages+len(h.Glyphs) {
		return nil, fmt.Errorf("%d lines, expected %d pages and %d shapes", len(lines), h.Pages, len(h.Glyphs))
	}
	d := &Drawings{h.Format, h.Weight, h.Core, h.Width, h.Colours, h.Dark, map[int][]int{}, make([][]DrawnLine, h.Pages)}
	for i := range d.Pages {
		if err := json.Unmarshal(lines[1+i], &d.Pages[i]); err != nil {
			return nil, fmt.Errorf("page %d: %w", i+1, err)
		}
	}
	for i, g := range h.Glyphs {
		var ops []int
		if err := json.Unmarshal(lines[1+h.Pages+i], &ops); err != nil {
			return nil, fmt.Errorf("glyph %d: %w", g, err)
		}
		d.Outlines[g] = ops
	}
	return d, nil
}

var hexColour = regexp.MustCompile(`^#[0-9a-f]{6}$`)

// ReadDrawings reads the output of content/tools/draw_pages.py, adds the colours and checks it against the core content.
func ReadDrawings(raw, colours []byte, core *Core, coreHash string) (*Drawings, error) {
	var d Drawings
	if err := json.Unmarshal(raw, &d); err != nil {
		return nil, err
	}
	type set struct {
		Text  string
		Rules map[string]string
	}
	var chosen struct {
		set
		Dark set
	}
	if err := json.Unmarshal(colours, &chosen); err != nil {
		return nil, fmt.Errorf("colours.json: %w", err)
	}
	if len(chosen.Rules) != len(core.Rules) || len(chosen.Dark.Rules) != len(core.Rules) {
		return nil, fmt.Errorf("colours.json does not name %d rules for light and dark", len(core.Rules))
	}
	d.Colours, d.Dark = []string{chosen.Text}, []string{chosen.Dark.Text}
	for _, rule := range core.Rules {
		d.Colours = append(d.Colours, chosen.Rules[rule])
		d.Dark = append(d.Dark, chosen.Dark.Rules[rule])
	}
	return &d, d.Check(core, coreHash)
}

// Check verifies that the drawings are complete and belong to this core content.
func (d *Drawings) Check(core *Core, coreHash string) error {
	if d.Format != 1 {
		return fmt.Errorf("unknown format %d", d.Format)
	}
	if d.Core != coreHash {
		return fmt.Errorf("made from other content; draw the pages again")
	}
	if len(d.Colours) != len(core.Rules)+1 || len(d.Dark) != len(d.Colours) {
		return fmt.Errorf("%d colours, %d dark", len(d.Colours), len(d.Dark))
	}
	for _, c := range slices.Concat(d.Colours, d.Dark) {
		if !hexColour.MatchString(c) {
			return fmt.Errorf("%q is not a colour", c)
		}
	}
	if len(d.Pages) != Pages || d.Width <= 0 {
		return fmt.Errorf("%d pages", len(d.Pages))
	}
	for id, ops := range d.Outlines {
		if err := checkOutline(ops); err != nil {
			return fmt.Errorf("glyph %d: %w", id, err)
		}
	}
	counts := core.lineWords()
	for p, page := range d.Pages {
		if len(page) != len(core.Lines[p]) {
			return fmt.Errorf("page %d has %d lines, expected %d", p+1, len(page), len(core.Lines[p]))
		}
		for n, line := range page {
			at := "page " + strconv.Itoa(p+1) + " line " + strconv.Itoa(n+1)
			printed := core.Lines[p][n]
			if printed.Kind == 'S' {
				if line.Heading != printed.Surah {
					return fmt.Errorf("%s: wrong surah heading", at)
				}
				continue
			}
			if line.Heading != 0 || len(line.Words) != counts[p][n] {
				return fmt.Errorf("%s: %d words, expected %d", at, len(line.Words), counts[p][n])
			}
			if line.Scale < 0.85 || line.Scale > 1.01 {
				return fmt.Errorf("%s: letters scaled to %v", at, line.Scale)
			}
			for w, word := range line.Words {
				if len(word) == 0 || len(word)%4 != 0 {
					return fmt.Errorf("%s: word %d is not complete", at, w+1)
				}
				for i := 0; i < len(word); i += 4 {
					if len(d.Outlines[word[i]]) == 0 {
						return fmt.Errorf("%s: glyph %d has no shape", at, word[i])
					}
					if word[i+3] < 0 || word[i+3] >= len(d.Colours) {
						return fmt.Errorf("%s: unknown rule %d", at, word[i+3])
					}
				}
			}
		}
	}
	return nil
}

func checkOutline(ops []int) error {
	if len(ops) == 0 || ops[0] != 0 || ops[len(ops)-1] != 4 {
		return fmt.Errorf("the shape is not closed")
	}
	points := [...]int{2, 2, 4, 6, 0}
	i := 0
	for i < len(ops) {
		if ops[i] < 0 || ops[i] >= len(points) {
			return fmt.Errorf("unknown drawing step %d", ops[i])
		}
		i += 1 + points[ops[i]]
	}
	if i != len(ops) {
		return fmt.Errorf("the shape is cut off")
	}
	return nil
}

// lineWords counts the words on every printed line, with one for each ayah number. Headings count 0, a basmala 4.
func (c *Core) lineWords() [][]int {
	before := make([]int, len(c.Ayat)+1) // words and ayah numbers before each ayah
	for _, s := range c.Surahs {
		for i := s.Start; i < s.Start+s.Ayat; i++ {
			text := []rune(c.Ayat[i])
			if i == s.Start {
				text = text[c.Basmala[s.Number-1]:]
			}
			before[i+1] = before[i] + len(Words(text)) + 1
		}
	}
	counts, end := make([][]int, len(c.Lines)), before[len(c.Ayat)]
	for p := len(c.Lines) - 1; p >= 0; p-- {
		counts[p] = make([]int, len(c.Lines[p]))
		for n := len(c.Lines[p]) - 1; n >= 0; n-- {
			switch l := c.Lines[p][n]; l.Kind {
			case 'T':
				start := before[c.Surahs[l.Surah-1].Start+l.Ayah-1] + l.Word
				counts[p][n], end = end-start, start
			case 'B':
				counts[p][n] = 4
			}
		}
	}
	return counts
}
