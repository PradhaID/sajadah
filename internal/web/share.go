package web

import (
	"bytes"
	"container/list"
	"fmt"
	"image"
	"image/color"
	"image/png"
	"math"
	"net/http"
	"strconv"
	"strings"
	"sync"
	"time"

	"golang.org/x/image/draw"
	"golang.org/x/image/vector"

	"github.com/PradhaID/sajadah/internal/quran"
)

// Share images: one ayah drawn from the page glyphs, for link previews (decision 0007).
const (
	shareW, shareH = 1200, 630
	shareWeight    = "bold"
	shareMargin    = 84  // left and right, in pixels
	shareTop       = 44  // space above the text
	shareBottom    = 130 // space below it, for the logo
	shareCard      = 512 // where the paper ends
	minPitch       = 46  // smallest distance between rows, in pixels; smaller letters are hard to read in a preview
	shareKept      = 512
)

var (
	sharePaper = color.RGBA{0xff, 0xfc, 0xf5, 0xff}
	shareInk   = color.RGBA{0x25, 0x2b, 0x25, 0xff}
)

// shareWord is one printed word: its glyphs relative to the word's left edge, and its size, in font units.
type shareWord struct {
	glyphs      [][4]int // glyph, x, y (down), rule
	width       int
	top, bottom int
}

// shareImages draws and keeps the images.
type shareImages struct {
	mu    sync.Mutex
	kept  map[string]*list.Element
	order *list.List // most recent first
	slots chan struct{}
}

type sharePNG struct {
	key  string
	data []byte
}

func newShareImages() *shareImages {
	return &shareImages{kept: map[string]*list.Element{}, order: list.New(), slots: make(chan struct{}, 2)}
}

func (c *shareImages) get(key string, make func() ([]byte, error)) ([]byte, error) {
	c.mu.Lock()
	if e, ok := c.kept[key]; ok {
		c.order.MoveToFront(e)
		c.mu.Unlock()
		return e.Value.(sharePNG).data, nil
	}
	c.mu.Unlock()
	c.slots <- struct{}{}
	data, err := make()
	<-c.slots
	if err != nil {
		return nil, err
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	if _, ok := c.kept[key]; !ok {
		c.kept[key] = c.order.PushFront(sharePNG{key, data})
		for c.order.Len() > shareKept {
			old := c.order.Remove(c.order.Back()).(sharePNG)
			delete(c.kept, old.key)
		}
	}
	return data, nil
}

// shareAddress is the image of an ayah, or of the site when the ayah is too long to show well.
func (s *Server) shareAddress(k quran.Key) string {
	fits, known := s.fits.Load(k)
	if !known {
		_, ok := s.shareRows(k)
		fits, _ = s.fits.LoadOrStore(k, ok)
	}
	if !fits.(bool) {
		return "/share/" + s.version + "/site.png"
	}
	return fmt.Sprintf("/share/%s/%d-%d.png", s.version, k.Surah, k.Ayah)
}

func (s *Server) shareRoutes() {
	s.mux.HandleFunc("GET /share/{version}/{name}", func(w http.ResponseWriter, r *http.Request) {
		name := r.PathValue("name")
		if r.PathValue("version") != s.version || !strings.HasSuffix(name, ".png") {
			http.NotFound(w, r)
			return
		}
		name = strings.TrimSuffix(name, ".png")
		render := func() ([]byte, error) { return s.drawShare(nil) }
		if name != "site" {
			a, b, ok := strings.Cut(name, "-")
			surah, err1 := strconv.Atoi(a)
			ayah, err2 := strconv.Atoi(b)
			k := quran.Key{Surah: surah, Ayah: ayah}
			if _, valid := s.release.Core.Index(k); !ok || err1 != nil || err2 != nil || !valid || name != fmt.Sprintf("%d-%d", surah, ayah) {
				http.NotFound(w, r)
				return
			}
			rows, fits := s.shareRows(k)
			if !fits {
				http.NotFound(w, r)
				return
			}
			render = func() ([]byte, error) { return s.drawShare(rows) }
		}
		data, err := s.share.get(name, render)
		if err != nil {
			http.Error(w, "internal error", http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "image/png")
		w.Header().Set("Cache-Control", "public, max-age=31536000, immutable")
		// With its length, and in parts when asked: apps that draw link previews can be strict about both.
		http.ServeContent(w, r, "", time.Time{}, bytes.NewReader(data))
	})
}

// shareWords collects the printed words of an ayah, with its number, in reading order.
func (s *Server) shareWords(k quran.Key) ([]shareWord, error) {
	core, file := s.release.Core, s.release.Pages[shareWeight]
	i, _ := core.Index(k)
	var out []shareWord
	for page := core.PageOf(i); page <= quran.Pages; page++ {
		lines, err := file.Page(page)
		if err != nil {
			return nil, err
		}
		found := false
		for n, line := range lines {
			ayat := s.release.LineAyat(core.Lines[page-1][n], len(line.Words))
			x := 0
			for w, word := range line.Words {
				start := x
				var sw shareWord
				left, right := math.MaxInt, math.MinInt
				sw.top, sw.bottom = math.MaxInt, math.MinInt
				for g := 0; g < len(word); g += 4 {
					x += word[g+1]
					ops, ok := file.Outlines[word[g]]
					if !ok {
						return nil, fmt.Errorf("glyph %d has no shape", word[g])
					}
					sw.glyphs = append(sw.glyphs, [4]int{word[g], x - start, -word[g+2], word[g+3]})
					for p := 0; p < len(ops); {
						size := [...]int{2, 2, 4, 6, 0}[ops[p]]
						for q := p + 1; q < p+1+size; q += 2 {
							left, right = min(left, x-start+ops[q]), max(right, x-start+ops[q])
							sw.top, sw.bottom = min(sw.top, -word[g+2]-ops[q+1]), max(sw.bottom, -word[g+2]-ops[q+1])
						}
						p += 1 + size
					}
				}
				if ayat == nil || w >= len(ayat) || ayat[w] != k || left > right {
					continue
				}
				found = true
				for g := range sw.glyphs {
					sw.glyphs[g][1] -= left
				}
				sw.width = right - left
				out = append(out, sw)
			}
		}
		if !found && len(out) > 0 {
			break // the ayah ended on the page before
		}
		if len(out) > 0 && page > core.PageOf(i)+1 {
			break
		}
	}
	if len(out) == 0 {
		return nil, fmt.Errorf("ayah %v has no drawn words", k)
	}
	return out, nil
}

// shareRow is a row of words, right to left, and the scale that fits all rows.
type shareRows struct {
	rows  [][]shareWord
	scale float64 // pixels per font unit
	pitch float64 // font units between rows
}

// shareRows sets the words in rows. fits is false when the letters would be too small.
func (s *Server) shareRows(k quran.Key) (*shareRows, bool) {
	words, err := s.shareWords(k)
	if err != nil {
		return nil, false
	}
	width := s.release.Pages[shareWeight].Width
	pitch := float64(width) * lineStep / unit * 0.86 // a little closer than on the page; the tallest marks still clear
	gap := width * 9 / unit
	// Fewest rows first; more rows make each row narrower and the letters larger, until the height runs out.
	best := (*shareRows)(nil)
	for limit := width; limit >= width/4; limit -= width / 20 {
		var rows [][]shareWord
		var row []shareWord
		used, widest := 0, 0
		for _, w := range words {
			if len(row) > 0 && used+gap+w.width > limit {
				rows, row, used = append(rows, row), nil, 0
			}
			if len(row) > 0 {
				used += gap
			}
			row, used = append(row, w), used+w.width
			widest = max(widest, used)
		}
		rows = append(rows, row)
		if widest > limit {
			continue // one word is wider than the row
		}
		scale := min(float64(shareW-2*shareMargin)/float64(widest), float64(shareH-shareTop-shareBottom)/(pitch*float64(len(rows))))
		if best == nil || scale > best.scale {
			best = &shareRows{rows, scale, pitch}
		}
	}
	if best == nil || best.scale*best.pitch < minPitch {
		return nil, false
	}
	best.scale = min(best.scale, 140/best.pitch) // short ayahs: no larger than a comfortable size
	return best, true
}

// drawShare draws an ayah's rows, or the site image when rows is nil.
func (s *Server) drawShare(rows *shareRows) ([]byte, error) {
	img := image.NewRGBA(image.Rect(0, 0, shareW, shareH))
	// The ground with its scenery, made by design/icons.sh. An ayah stands on plain paper above it.
	name, size, middle := "share-site.png", 330, shareH/2
	if rows != nil {
		name, size, middle = "share-ayah.png", 92, (shareCard+shareH)/2
	}
	ground, err := picture(name)
	if err != nil {
		return nil, err
	}
	draw.Draw(img, img.Bounds(), ground, image.Point{}, draw.Src)
	if rows != nil {
		s.fillRound(img, image.Rect(28, 28, shareW-28, shareCard), 36, sharePaper)
	}
	logo, err := picture("share-logo.png")
	if err != nil {
		return nil, err
	}
	h := size * logo.Bounds().Dy() / logo.Bounds().Dx()
	draw.CatmullRom.Scale(img, image.Rect(shareW/2-size/2, middle-h/2, shareW/2+size/2, middle+h/2), logo, logo.Bounds(), draw.Over, nil)
	if rows != nil {
		file := s.release.Pages[shareWeight]
		colours := map[int]color.RGBA{0: shareInk}
		for rule, hex := range file.Colours { // by rule number; 0 is plain text, which keeps shareInk
			if c, err := parseHex(hex); err == nil && rule > 0 {
				colours[rule] = c
			}
		}
		total := rows.pitch * float64(len(rows.rows)) * rows.scale
		top := shareTop + (float64(shareH-shareTop-shareBottom)-total)/2
		layers := map[int]*vector.Rasterizer{}
		layer := func(rule int) *vector.Rasterizer {
			if _, ok := colours[rule]; !ok {
				rule = 0
			}
			if layers[rule] == nil {
				layers[rule] = vector.NewRasterizer(shareW, shareH)
			}
			return layers[rule]
		}
		gap := float64(file.Width * 9 / unit)
		for n, row := range rows.rows {
			used := 0.0
			for i, w := range row {
				if i > 0 {
					used += gap
				}
				used += float64(w.width)
			}
			// Right to left, centred; the baseline sits as on a printed page.
			right := float64(shareW)/2 + used*rows.scale/2
			base := top + (float64(n)+0.62)*rows.pitch*rows.scale
			x := right
			for _, w := range row {
				x -= float64(w.width) * rows.scale
				for _, g := range w.glyphs {
					outline(layer(g[3]), file.Outlines[g[0]], x+float64(g[1])*rows.scale, base+float64(g[2])*rows.scale, rows.scale)
				}
				x -= gap * rows.scale
			}
		}
		for rule, r := range layers {
			r.Draw(img, img.Bounds(), image.NewUniform(colours[rule]), image.Point{})
		}
	}
	var b bytes.Buffer
	if err := (&png.Encoder{CompressionLevel: png.BestCompression}).Encode(&b, img); err != nil {
		return nil, err
	}
	return b.Bytes(), nil
}

// outline adds a glyph: ops in font units, y up, placed with its origin at (x, y) in pixels.
func outline(r *vector.Rasterizer, ops []int, x, y, scale float64) {
	p := func(i int) (float32, float32) {
		return float32(x + float64(ops[i])*scale), float32(y - float64(ops[i+1])*scale)
	}
	for i := 0; i < len(ops); {
		switch ops[i] {
		case 0:
			r.MoveTo(p(i + 1))
			i += 3
		case 1:
			r.LineTo(p(i + 1))
			i += 3
		case 2:
			ax, ay := p(i + 1)
			bx, by := p(i + 3)
			r.QuadTo(ax, ay, bx, by)
			i += 5
		case 3:
			ax, ay := p(i + 1)
			bx, by := p(i + 3)
			cx, cy := p(i + 5)
			r.CubeTo(ax, ay, bx, by, cx, cy)
			i += 7
		default:
			r.ClosePath()
			i++
		}
	}
}

// fillRound fills a rectangle with rounded corners.
func (s *Server) fillRound(img *image.RGBA, at image.Rectangle, radius float32, c color.RGBA) {
	r := vector.NewRasterizer(shareW, shareH)
	x0, y0, x1, y1 := float32(at.Min.X), float32(at.Min.Y), float32(at.Max.X), float32(at.Max.Y)
	k := radius * 0.5523
	r.MoveTo(x0+radius, y0)
	r.LineTo(x1-radius, y0)
	r.CubeTo(x1-radius+k, y0, x1, y0+radius-k, x1, y0+radius)
	r.LineTo(x1, y1-radius)
	r.CubeTo(x1, y1-radius+k, x1-radius+k, y1, x1-radius, y1)
	r.LineTo(x0+radius, y1)
	r.CubeTo(x0+radius-k, y1, x0, y1-radius+k, x0, y1-radius)
	r.LineTo(x0, y0+radius)
	r.CubeTo(x0, y0+radius-k, x0+radius-k, y0, x0+radius, y0)
	r.ClosePath()
	r.Draw(img, img.Bounds(), image.NewUniform(c), image.Point{})
}

func picture(name string) (image.Image, error) {
	data, err := files.ReadFile("static/" + name)
	if err != nil {
		return nil, err
	}
	return png.Decode(bytes.NewReader(data))
}

func parseHex(hex string) (color.RGBA, error) {
	var c color.RGBA
	_, err := fmt.Sscanf(hex, "#%02x%02x%02x", &c.R, &c.G, &c.B)
	c.A = 0xff
	return c, err
}
