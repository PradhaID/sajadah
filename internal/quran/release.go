package quran

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io/fs"
	"strings"
)

// Release is a finished set of packs, opened for reading.
type Release struct {
	Version      string
	Core         *Core
	Pages        map[string]*PageFile    // by weight
	Translations map[string]*Translation // the standard one of each language: the first listed in sources.json
	All          []*Translation          // every translation, in the order of sources.json
	Lessons      []Level
	Manifest     []byte            // manifest.json as built, for the app to download
	Files        map[string][]byte // the packs it names, compressed and checked, by file name
	words        []int             // words in each ayah, without the basmala
}

// OpenRelease reads the output of cmd/build-content and checks every file against the manifest. The manifest itself
// is trusted: the server reads its own files. An app that downloads them must use ReadManifest.
func OpenRelease(dir fs.FS) (*Release, error) {
	raw, err := fs.ReadFile(dir, "manifest.json")
	if err != nil {
		return nil, err
	}
	var m Manifest
	if err := json.Unmarshal(raw, &m); err != nil {
		return nil, err
	}
	r := &Release{Version: m.Version, Pages: map[string]*PageFile{}, Translations: map[string]*Translation{}, Manifest: raw, Files: map[string][]byte{}}
	coreHash, lessons := "", []byte(nil)
	for _, p := range m.Packs {
		file, err := fs.ReadFile(dir, p.File)
		if err != nil {
			return nil, err
		}
		plain, err := OpenPack(p, file)
		if err != nil {
			return nil, err
		}
		r.Files[p.File] = file
		weight, isPages := strings.CutPrefix(p.Name, "pages-")
		switch {
		case p.Name == "core":
			coreHash, r.Core = p.Content, &Core{}
			if err := json.Unmarshal(plain, r.Core); err != nil {
				return nil, err
			}
			if err := r.Core.Check(nil); err != nil {
				return nil, err
			}
		case isPages:
			if r.Pages[weight], err = openPages(plain); err != nil {
				return nil, fmt.Errorf("%s: %w", p.File, err)
			}
		case p.Name == "lessons":
			lessons = plain
		case strings.HasPrefix(p.Name, "translation-"):
			t := &Translation{}
			if err := json.Unmarshal(plain, t); err != nil {
				return nil, err
			}
			if len(t.Ayat) != Ayat || len(t.Notes) != Ayat {
				return nil, fmt.Errorf("%s is incomplete", p.File)
			}
			if r.Translations[t.Language] == nil {
				r.Translations[t.Language] = t
			}
			r.All = append(r.All, t)
		}
	}
	if r.Core == nil {
		return nil, fmt.Errorf("the release has no core pack")
	}
	if r.Lessons, err = ReadLessons(lessons, r.Core); err != nil {
		return nil, err
	}
	for _, weight := range Weights {
		if p := r.Pages[weight]; p == nil || p.Core != coreHash {
			return nil, fmt.Errorf("the %s pages are missing or belong to other content", weight)
		}
	}
	for _, s := range r.Core.Surahs {
		for a := 1; a <= s.Ayat; a++ {
			r.words = append(r.words, len(Words([]rune(r.Core.AyahText(s.Number, a)))))
		}
	}
	return r, nil
}

// Index returns the position of an ayah in the Quran, from 0, or false if there is no such ayah.
func (c *Core) Index(k Key) (int, bool) {
	if k.Surah < 1 || k.Surah > len(c.Surahs) || k.Ayah < 1 || k.Ayah > c.Surahs[k.Surah-1].Ayat {
		return 0, false
	}
	return c.Surahs[k.Surah-1].Start + k.Ayah - 1, true
}

// At returns the ayah at a position in the Quran.
func (c *Core) At(i int) Key {
	s := last(len(c.Surahs), func(n int) bool { return c.Surahs[n].Start <= i })
	return Key{s + 1, i - c.Surahs[s].Start + 1}
}

// PageOf returns the page, from 1, on which an ayah starts.
func (c *Core) PageOf(i int) int {
	return last(len(c.Pages), func(n int) bool { return c.Pages[n] <= i }) + 1
}

// JuzOf returns the juz, from 1, of an ayah.
func (c *Core) JuzOf(i int) int {
	return last(len(c.Juz), func(n int) bool { return c.Juz[n] <= i }) + 1
}

// PageAyat returns the positions of the first ayah on a page and of the first one after it.
func (c *Core) PageAyat(page int) (from, to int) {
	if page == len(c.Pages) {
		return c.Pages[page-1], len(c.Ayat)
	}
	return c.Pages[page-1], c.Pages[page]
}

// AyahText returns an ayah without the basmala that the source puts before the first ayah of a surah.
func (c *Core) AyahText(surah, ayah int) string {
	text := c.Ayat[c.Surahs[surah-1].Start+ayah-1]
	if ayah == 1 {
		text = string([]rune(text)[c.Basmala[surah-1]:])
	}
	return text
}

// last returns the largest n below size for which ok holds. ok must hold for 0 and never again once it fails.
func last(size int, ok func(int) bool) int {
	low, high := 0, size
	for high-low > 1 {
		if mid := (low + high) / 2; ok(mid) {
			low = mid
		} else {
			high = mid
		}
	}
	return low
}

// LineAyat names the ayah of every drawn word on a line: words and ayah numbers. It is empty for a heading or basmala.
func (r *Release) LineAyat(l Line, words int) []Key {
	if l.Kind != 'T' {
		return nil
	}
	i, _ := r.Core.Index(Key{l.Surah, l.Ayah})
	out, w := make([]Key, 0, words), l.Word
	for len(out) < words {
		out = append(out, r.Core.At(i))
		if w++; w > r.words[i] {
			i, w = i+1, 0
		}
	}
	return out
}

// PageFile is a page pack that is read one page at a time.
type PageFile struct {
	drawingsHead
	Outlines map[int][]int
	pages    [][]byte
}

func openPages(data []byte) (*PageFile, error) {
	lines := bytes.Split(bytes.TrimSuffix(data, []byte("\n")), []byte("\n"))
	p := &PageFile{Outlines: map[int][]int{}}
	if err := json.Unmarshal(lines[0], &p.drawingsHead); err != nil {
		return nil, err
	}
	if p.Pages != Pages || len(lines) != 1+Pages+len(p.Glyphs) || len(p.Colours) != len(p.Dark) {
		return nil, fmt.Errorf("the page pack is incomplete")
	}
	p.pages = lines[1 : 1+Pages]
	for i, g := range p.Glyphs {
		var ops []int
		if err := json.Unmarshal(lines[1+Pages+i], &ops); err != nil {
			return nil, err
		}
		if err := checkOutline(ops); err != nil {
			return nil, fmt.Errorf("glyph %d: %w", g, err)
		}
		p.Outlines[g] = ops
	}
	return p, nil
}

// Page reads one page, from 1.
func (p *PageFile) Page(n int) ([]DrawnLine, error) {
	var lines []DrawnLine
	err := json.Unmarshal(p.pages[n-1], &lines)
	return lines, err
}
