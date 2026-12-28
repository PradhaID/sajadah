package web

import (
	"fmt"
	"html"
	"math"
	"slices"
	"strconv"

	"github.com/PradhaID/sajadah/internal/quran"
)

// Vertical places on a page, as shares of 992 units of text width. Checked for all 604 pages: no lines touch.
const (
	unit      = 992
	firstLine = 100
	lineStep  = 132
	below     = 80
	coarse    = 3  // font units per drawing unit: under a quarter pixel between letters on a page 704 pixels wide, and a fifth smaller
	side      = 20 // free space left and right, for marks that reach past the edge
)

// makeShapes turns outlines into path data, y down.
func makeShapes(outlines map[int][]int) map[int]string {
	out := make(map[int]string, len(outlines))
	for id, ops := range outlines {
		var b []byte
		cx, cy, sx, sy := 0, 0, 0, 0 // current point and start of this contour
		for i := 0; i < len(ops); {
			op := ops[i]
			points := make([]int, [...]int{2, 2, 4, 6, 0}[op])
			for n := range points {
				points[n] = round(ops[i+1+n]) // the point itself, not the step, so errors do not add up
			}
			i += 1 + len(points)
			b = append(b, "mlqcz"[op])
			if op == 4 {
				cx, cy = sx, sy
				continue
			}
			for n := 0; n < len(points); n += 2 {
				b = number(b, points[n]-cx)
				b = number(b, -points[n+1]-cy)
			}
			cx, cy = points[len(points)-2], -points[len(points)-1]
			if op == 0 {
				sx, sy = cx, cy
			}
		}
		out[id] = string(b)
	}
	return out
}

// round turns font units into drawing units.
func round(n int) int { return int(math.Round(float64(n) / coarse)) }

// number adds n to path data, with a space only where one is needed.
func number(b []byte, n int) []byte {
	if last := b[len(b)-1]; n >= 0 && last >= '0' && last <= '9' {
		b = append(b, ' ')
	}
	return strconv.AppendInt(b, int64(n), 10)
}

// drawPage writes one page as SVG. It is hidden from screen readers, which get the text instead.
func (s *Server) drawPage(weight string, page int, names func(surah int) string) ([]byte, error) {
	lines, err := s.release.Pages[weight].Page(page)
	if err != nil {
		return nil, err
	}
	d := s.newDrawing(weight, strconv.Itoa(page), firstLine+(len(lines)-1)*lineStep+below)
	starts := map[quran.Key]bool{}
	for _, i := range s.release.Core.Juz[1:] { // juz 1 opens the mushaf and needs no mark
		starts[s.release.Core.At(i)] = true
	}
	for n, line := range lines {
		y := d.unit(firstLine + n*lineStep)
		if line.Heading > 0 {
			d.heading(y, names(line.Heading), s.release.Core.Surahs[line.Heading-1].Arabic)
			continue
		}
		ayat := s.release.LineAyat(s.release.Core.Lines[page-1][n], len(line.Words))
		// The first ayah of a juz gets a double line under it, as some printed mushafs mark it.
		var first []int
		for w, k := range ayat {
			if starts[k] {
				first = append(first, w)
			}
		}
		if boxes := s.behind(weight, line, first); len(boxes) > 0 {
			left, right := boxes[0].x, boxes[0].x+boxes[0].w
			for _, b := range boxes[1:] {
				left, right = min(left, b.x), max(right, b.x+b.w)
			}
			d.under = &box{x: left, w: right - left}
		}
		if err := d.line(line, y, ayat, 0); err != nil {
			return nil, fmt.Errorf("page %d: %w", page, err)
		}
	}
	return d.end(), nil
}

// drawLine writes one printed line, with only one rule coloured (0: all) and a background behind some words.
func (s *Server) drawLine(weight string, page, n, rule int, words ...int) ([]byte, error) {
	lines, err := s.release.Pages[weight].Page(page)
	if err != nil {
		return nil, err
	}
	d := s.newDrawing(weight, fmt.Sprintf("%d-%d-%d", page, n, rule), firstLine+below)
	if err := d.line(lines[n], d.unit(firstLine), nil, rule, s.behind(weight, lines[n], words)...); err != nil {
		return nil, fmt.Errorf("page %d: %w", page, err)
	}
	return d.end(), nil
}

// Longer ayat are not drawn apart from their page: they fill much of it already.
const ayahRows = 6

// drawAyah writes one ayah by itself: its printed words in centred rows as wide as a page. It returns nothing for a long one.
func (s *Server) drawAyah(weight string, k quran.Key) ([]byte, error) {
	words, err := s.shareWords(weight, k)
	if err != nil {
		return nil, err
	}
	width := s.release.Pages[weight].Width
	gap := width * 9 / unit
	var rows [][]shareWord
	var widths []int
	for _, w := range words {
		if n := len(rows) - 1; n >= 0 && widths[n]+gap+w.width <= width {
			rows[n], widths[n] = append(rows[n], w), widths[n]+gap+w.width
		} else {
			rows, widths = append(rows, []shareWord{w}), append(widths, w.width)
		}
	}
	if len(rows) > ayahRows {
		return nil, nil
	}
	d := s.newDrawing(weight, "a", firstLine+(len(rows)-1)*lineStep+below)
	for n, row := range rows {
		y, x := d.unit(firstLine+n*lineStep), (width+widths[n])/2 // right to left
		for _, w := range row {
			x -= w.width
			d.b = append(d.b, `<g>`...)
			for _, g := range w.glyphs {
				if err := d.glyph(g[0], round(x+g[1]), y+round(g[2]), g[3]); err != nil {
					return nil, fmt.Errorf("ayah %v: %w", k, err)
				}
			}
			d.b = append(d.b, `</g>`...)
			x -= gap
		}
	}
	return d.end(), nil
}

// drawWord writes one printed word, as large as it can be.
func (s *Server) drawWord(weight string, page, n, word int) ([]byte, error) {
	lines, err := s.release.Pages[weight].Page(page)
	if err != nil {
		return nil, err
	}
	b := s.behind(weight, lines[n], []int{word})
	if len(b) == 0 {
		return nil, fmt.Errorf("page %d line %d has no word %d", page, n+1, word+1)
	}
	d := s.newDrawing(weight, fmt.Sprintf("%d-%d-w%d", page, n, word), 0)
	d.alone = word + 1
	scale := lines[n].Scale
	d.b = fmt.Appendf(d.b[:0], `<svg class="mushaf word" viewBox="%d %d %d %d" aria-hidden="true">`, int(float64(b[0].x)*scale)+round(int(lines[n].Left)), b[0].y+d.unit(firstLine), int(float64(b[0].w)*scale), b[0].h)
	only := quran.DrawnLine{Scale: lines[n].Scale, Left: lines[n].Left, Words: lines[n].Words}
	if err := d.line(only, d.unit(firstLine), nil, -1); err != nil {
		return nil, err
	}
	return d.end(), nil
}

// drawing is an SVG being written. Each shape is written once, numbered in order of use.
type drawing struct {
	b, defs []byte
	ids     map[int]int
	shapes  map[int]string
	alone   int    // when 1 or more: draw only this word, counted from 1
	under   *box   // when set: a double line under these words of the next line, for the start of a juz
	name    string // keeps shape ids apart when a document holds several drawings
	width   int    // in font units
}

func (d *drawing) unit(n int) int { return round(n * d.width / unit) }

func (s *Server) newDrawing(weight, name string, height int) *drawing {
	d := &drawing{b: make([]byte, 0, 200<<10), ids: map[int]int{}, shapes: s.shapes[weight], name: name, width: s.release.Pages[weight].Width}
	d.b = fmt.Appendf(d.b, `<svg class="mushaf" viewBox="%d 0 %d %d" aria-hidden="true">`, -d.unit(side), round(d.width)+2*d.unit(side), d.unit(height))
	return d
}

// line adds a line. ayat names the ayah of each word, if known. only limits the colours to one rule; 0 keeps all.
func (d *drawing) line(line quran.DrawnLine, y int, ayat []quran.Key, only int, behind ...box) error {
	d.b = fmt.Appendf(d.b, `<g transform="translate(%d %d)`, round(int(line.Left)), y)
	if line.Scale != 1 {
		d.b = fmt.Appendf(d.b, `scale(%g 1)`, line.Scale)
	}
	d.b = append(d.b, `">`...)
	for _, r := range behind {
		d.b = fmt.Appendf(d.b, `<rect class="mark" x="%d" y="%d" width="%d" height="%d" rx="90"/>`, r.x, r.y, r.w, r.h)
	}
	if u := d.under; u != nil {
		for _, at := range []int{46, 56} {
			d.b = fmt.Appendf(d.b, `<rect class="juz-line" x="%d" y="%d" width="%d" height="%d"/>`, u.x, d.unit(at), u.w, max(1, d.unit(3)))
		}
		d.under = nil
	}
	x := 0
	for w, word := range line.Words {
		if d.alone > 0 && w+1 != d.alone {
			for i := 1; i < len(word); i += 4 {
				x += word[i]
			}
			continue
		}
		d.b = append(d.b, `<g`...)
		if ayat != nil {
			d.b = fmt.Appendf(d.b, ` data-a="%v"`, ayat[w])
		}
		d.b = append(d.b, '>')
		for i := 0; i < len(word); i += 4 {
			x += word[i+1]
			rule := word[i+3]
			if only != 0 && rule != only {
				rule = 0
			}
			if err := d.glyph(word[i], round(x), round(-word[i+2]), rule); err != nil {
				return err
			}
		}
		d.b = append(d.b, `</g>`...)
	}
	d.b = append(d.b, `</g>`...)
	return nil
}

// glyph places one shape, coloured when rule is not 0.
func (d *drawing) glyph(glyph, x, y, rule int) error {
	id, seen := d.ids[glyph]
	if !seen {
		shape, ok := d.shapes[glyph]
		if !ok {
			return fmt.Errorf("glyph %d has no shape", glyph)
		}
		id = len(d.ids)
		d.ids[glyph] = id
		d.defs = fmt.Appendf(d.defs, `<path id="p%s-%d" d="%s"/>`, d.name, id, shape)
	}
	d.b = fmt.Appendf(d.b, `<use href="#p%s-%d" x="%d" y="%d"`, d.name, id, x, y)
	if rule > 0 {
		d.b = fmt.Appendf(d.b, ` class="r%d"`, rule)
	}
	d.b = append(d.b, `/>`...)
	return nil
}

func (d *drawing) end() []byte {
	d.b = append(d.b, `<defs>`...)
	d.b = append(d.b, d.defs...)
	return append(d.b, `</defs></svg>`...)
}

type box struct{ x, y, w, h int }

// behind measures the space that words take on a line.
func (s *Server) behind(weight string, line quran.DrawnLine, words []int) []box {
	const pad = 60
	var out []box
	x := 0
	for w, word := range line.Words {
		left, top, right, bottom := math.MaxInt, math.MaxInt, math.MinInt, math.MinInt
		for i := 0; i < len(word); i += 4 {
			x += word[i+1]
			ops := s.release.Pages[weight].Outlines[word[i]]
			for n := 0; n < len(ops); {
				size := [...]int{2, 2, 4, 6, 0}[ops[n]]
				for p := n + 1; p < n+1+size; p += 2 {
					left, right = min(left, x+ops[p]), max(right, x+ops[p])
					top, bottom = min(top, -word[i+2]-ops[p+1]), max(bottom, -word[i+2]-ops[p+1])
				}
				n += 1 + size
			}
		}
		if slices.Contains(words, w) && left <= right {
			out = append(out, box{round(left) - pad, round(top) - pad/2, round(right-left) + 2*pad, round(bottom-top) + pad})
		}
	}
	return out
}

// heading draws a surah's opening band: a double frame with a medallion at each end, the Arabic name of the surah
// (its title, not Quran text) and its Latin name. The band keeps the space of one printed line.
func (d *drawing) heading(y int, latin, arabic string) {
	w, top, h := round(d.width), y-d.unit(74), d.unit(96)
	mid := top + h/2
	d.b = fmt.Appendf(d.b, `<g class="surah-head"><rect class="head" x="0" y="%d" width="%d" height="%d" rx="%d"/>`, top, w, h, d.unit(14))
	d.b = fmt.Appendf(d.b, `<rect class="head-in" x="%d" y="%d" width="%d" height="%d" rx="%d"/>`, d.unit(8), top+d.unit(8), w-2*d.unit(8), h-2*d.unit(8), d.unit(8))
	for _, cx := range []int{d.unit(52), w - d.unit(52)} {
		r := d.unit(30)
		// An eight-pointed star: two squares, one turned.
		d.b = fmt.Appendf(d.b, `<rect class="head-star" x="%d" y="%d" width="%d" height="%d"/><rect class="head-star" x="%d" y="%d" width="%d" height="%d" transform="rotate(45 %d %d)"/><circle class="head-dot" cx="%d" cy="%d" r="%d"/>`,
			cx-r, mid-r, 2*r, 2*r, cx-r, mid-r, 2*r, 2*r, cx, mid, cx, mid, d.unit(7))
	}
	d.b = fmt.Appendf(d.b, `<text class="head-ar" x="%d" y="%d" font-size="%d" direction="rtl" lang="ar">%s</text>`, w*62/100, mid+d.unit(14), d.unit(44), html.EscapeString(arabic))
	d.b = fmt.Appendf(d.b, `<text class="head" x="%d" y="%d" font-size="%d">%s</text></g>`, w*35/100, mid+d.unit(11), d.unit(30), html.EscapeString(latin))
}
