package quran

import (
	"bytes"
	"os"
	"reflect"
	"strings"
	"testing"
)

// sample makes complete drawings with one simple shape, so the checks can be tested without the fonts.
func sample(t *testing.T, core *Core) (raw, colours []byte) {
	t.Helper()
	d := Drawings{Format: 1, Weight: "bold", Core: "x", Width: 100, Outlines: map[int][]int{7: {0, 1, 1, 1, 2, 2, 4}}}
	for p, counts := range core.lineWords() {
		var page []DrawnLine
		for n, count := range counts {
			line := DrawnLine{Scale: 1}
			if core.Lines[p][n].Kind == 'S' {
				line = DrawnLine{Heading: core.Lines[p][n].Surah}
			}
			for range count {
				line.Words = append(line.Words, []int{7, 0, 0, 0})
			}
			page = append(page, line)
		}
		d.Pages = append(d.Pages, page)
	}
	raw, err := Encode(d)
	if err != nil {
		t.Fatal(err)
	}
	colours, err = os.ReadFile("../../content/colours.json")
	if err != nil {
		t.Fatal(err)
	}
	return raw, colours
}

func TestDrawings(t *testing.T) {
	core, _ := build(t)
	raw, colours := sample(t, core)
	whole, err := ReadDrawings(raw, colours, core, "x")
	if err != nil {
		t.Fatal("complete drawings were refused:", err)
	}
	lines, err := whole.EncodeLines()
	if err != nil {
		t.Fatal(err)
	}
	back, err := DecodeLines(lines)
	if err != nil {
		t.Fatal(err)
	}
	if !reflect.DeepEqual(whole, back) {
		t.Error("the page pack reads back differently")
	}
	if _, err := DecodeLines(lines[:bytes.LastIndexByte(lines[:len(lines)-1], '\n')+1]); err == nil {
		t.Error("a page pack with a missing line was accepted")
	}
	if _, err := ReadDrawings(raw, colours, core, "y"); err == nil {
		t.Error("drawings of another text were accepted")
	}
	if _, err := ReadDrawings(raw, []byte(strings.Replace(string(colours), "iqlab", "other", 1)), core, "x"); err == nil {
		t.Error("a rule without a colour was accepted")
	}
	for name, damage := range map[string]func(*Drawings){
		"missing page":    func(d *Drawings) { d.Pages = d.Pages[:603] },
		"missing line":    func(d *Drawings) { d.Pages[9] = d.Pages[9][:14] },
		"missing word":    func(d *Drawings) { l := &d.Pages[9][3]; l.Words = l.Words[1:] },
		"empty word":      func(d *Drawings) { d.Pages[9][3].Words[0] = nil },
		"cut word":        func(d *Drawings) { d.Pages[9][3].Words[0] = []int{7, 0, 0} },
		"missing shape":   func(d *Drawings) { d.Pages[9][3].Words[0][0] = 8 },
		"unknown rule":    func(d *Drawings) { d.Pages[9][3].Words[0][3] = 19 },
		"cut shape":       func(d *Drawings) { d.Outlines[7] = []int{0, 1, 1, 3, 2, 4} },
		"open shape":      func(d *Drawings) { d.Outlines[7] = []int{0, 1, 1} },
		"wrong heading":   func(d *Drawings) { d.Pages[0][0].Heading = 2 },
		"squeezed letter": func(d *Drawings) { d.Pages[9][3].Scale = .5 },
	} {
		d, err := ReadDrawings(raw, colours, core, "x")
		if err != nil {
			t.Fatal(err)
		}
		damage(d)
		if d.Check(core, "x") == nil {
			t.Errorf("%s was not noticed", name)
		}
	}
}
