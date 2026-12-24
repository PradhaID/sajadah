package web

import (
	"bytes"
	"fmt"
	"image/color"
	"image/png"
	"net/http"
	"strconv"
	"strings"
	"testing"

	"github.com/PradhaID/sajadah/internal/quran"
)

// A share image uses the same colour for a rule as the page does, and no other colours.
func TestShareColours(t *testing.T) {
	s := open(t)
	file := s.release.Pages[shareWeight]
	for _, k := range []quran.Key{{Surah: 1, Ayah: 1}, {Surah: 2, Ayah: 255}, {Surah: 112, Ayah: 4}} {
		rows, _ := s.shareRows(k)
		want := map[color.RGBA]bool{}
		for _, row := range rows.rows {
			for _, w := range row {
				for _, g := range w.glyphs {
					if g[3] > 0 {
						c, err := parseHex(file.Colours[g[3]])
						if err != nil {
							t.Fatal(err)
						}
						want[c] = true
					}
				}
			}
		}
		data, err := s.drawShare(rows)
		if err != nil {
			t.Fatal(err)
		}
		img, err := png.Decode(bytes.NewReader(data))
		if err != nil {
			t.Fatal(err)
		}
		seen := map[color.RGBA]int{}
		for y := range shareH - shareBottom { // above the logo
			for x := range shareW {
				seen[color.RGBAModel.Convert(img.At(x, y)).(color.RGBA)]++
			}
		}
		for _, hex := range file.Colours[1:] {
			c, _ := parseHex(hex)
			if want[c] != (seen[c] > 20) {
				t.Errorf("%v: %s: expected %v, %d points", k, hex, want[c], seen[c])
			}
		}
	}
}

func TestShareImages(t *testing.T) {
	s := open(t)
	base := "/share/" + s.version + "/"
	for _, name := range []string{"1-1", "2-255", "114-6", "site"} {
		w := get(s, base+name+".png")
		if w.Code != http.StatusOK || w.Header().Get("Content-Type") != "image/png" || !strings.Contains(w.Header().Get("Cache-Control"), "immutable") {
			t.Fatalf("%s: %d %v", name, w.Code, w.Header())
		}
		if w.Header().Get("Content-Length") != strconv.Itoa(w.Body.Len()) || w.Header().Get("Accept-Ranges") != "bytes" {
			t.Errorf("%s: %v", name, w.Header())
		}
		img, err := png.Decode(bytes.NewReader(w.Body.Bytes()))
		if err != nil || img.Bounds().Dx() != 1200 || img.Bounds().Dy() != 630 || w.Body.Len() > 300<<10 {
			t.Fatalf("%s: %v %v %d bytes", name, err, img.Bounds(), w.Body.Len())
		}
		// Not blank: the middle of the image holds dark letters (or the logo).
		dark := 0
		for y := 150; y < 450; y += 3 {
			for x := 200; x < 1000; x += 3 {
				if r, g, b, _ := img.At(x, y).RGBA(); r+g+b < 3*0x6000 {
					dark++
				}
			}
		}
		if dark < 200 {
			t.Errorf("%s: only %d dark points", name, dark)
		}
	}
	for _, bad := range []string{"0-1", "2-287", "2-01", "1-1.svg", "x"} {
		if w := get(s, base+bad+".png"); w.Code != http.StatusNotFound {
			t.Errorf("%s: %d", bad, w.Code)
		}
	}
	// A long ayah is never cut short: its page names the site image instead.
	if _, fits := s.shareRows(quran.Key{Surah: 2, Ayah: 282}); fits {
		t.Error("2:282 should not fit")
	}
	body := get(s, "/2:282").Body.String()
	if !strings.Contains(body, base+"site.png") {
		t.Error("2:282 should use the site image")
	}
	if body := get(s, "/id/2:255").Body.String(); !strings.Contains(body, `content="https://quran.pradha.id`+base+`2-255.png"`) || !strings.Contains(body, "summary_large_image") {
		t.Error("2:255 has no image of its own")
	}
	// Every ayah either fits or falls back, without errors; count the fallbacks.
	fall := 0
	for i := range s.release.Core.Ayat {
		if _, fits := s.shareRows(s.release.Core.At(i)); !fits {
			fall++
		}
	}
	t.Logf("%d of %d ayat use the site image", fall, len(s.release.Core.Ayat))
}

// TestVersion prints the version for scripts/publish.sh, which compares it on both processors.
func TestVersion(t *testing.T) {
	s := open(t)
	if shareSource == "" || !strings.HasPrefix(s.version, s.release.Version+"-") {
		t.Fatalf("version %q", s.version)
	}
	t.Logf("version: %s", s.version)
}

// TestOldVersion: a page opened before a release keeps working, and nothing is stored at the old address.
func TestOldVersion(t *testing.T) {
	s := open(t)
	for _, address := range []string{"/_page/%s/en/bold/both/50", "/_page/%s/id/bold/both/604", "/share/%s/1-1.png", "/share/%s/site.png"} {
		now, old := get(s, fmt.Sprintf(address, s.version)), get(s, fmt.Sprintf(address, "513345d1f79c-a3b80a297f36"))
		if now.Code != http.StatusOK || old.Code != http.StatusOK || !bytes.Equal(now.Body.Bytes(), old.Body.Bytes()) {
			t.Errorf("%s: %d now, %d old, same %v", address, now.Code, old.Code, bytes.Equal(now.Body.Bytes(), old.Body.Bytes()))
		}
		if c := now.Header().Get("Cache-Control"); !strings.Contains(c, "immutable") {
			t.Errorf("%s now: %q", address, c)
		}
		if c := old.Header().Get("Cache-Control"); c != "no-store" {
			t.Errorf("%s old: %q", address, c)
		}
	}
}
