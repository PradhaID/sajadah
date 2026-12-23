package web

import (
	"html"
	"os"
	"slices"
	"strings"
	"testing"

	"github.com/PradhaID/sajadah/internal/quran"
)

// The app holds the same explanations. UPDATE_WAQF=1 writes its copy.
func TestWaqfText(t *testing.T) {
	const file = "../../mobile/lib/content/waqf_text.dart"
	want := "// Made from internal/web/waqf.json: UPDATE_WAQF=1 go test ./internal/web -run TestWaqfText\n// dart format off\nconst waqfJson = r'''\n" + string(waqfJSON) + "''';\n"
	if os.Getenv("UPDATE_WAQF") != "" {
		if err := os.WriteFile(file, []byte(want), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	if got, err := os.ReadFile(file); err != nil || string(got) != want {
		t.Errorf("the app's waqf text differs: run with UPDATE_WAQF=1 (%v)", err)
	}
	for _, x := range slices.Concat(waqfText.Signs, waqfText.More) {
		if waqfText.Advice[x.Advice] == nil || x.Mark == "" || strings.Contains(x.Mark, "'''") {
			t.Errorf("%+v", x)
		}
	}
	for _, x := range slices.Concat(waqfText.Signs, waqfText.More, waqfText.Kinds) {
		if x.Name["id"] == "" || x.Name["en"] == "" || x.Text["id"] == "" || x.Text["en"] == "" {
			t.Errorf("%+v lacks a language", x)
		}
	}
}

func TestWaqfPage(t *testing.T) {
	t.Parallel()
	s := open(t)
	for _, t2 := range languages {
		body := html.UnescapeString(get(s, t2.Prefix+"/waqf").Body.String())
		last := 0
		for i, x := range waqfText.Signs {
			if x.Code != signs[i].char || !signs[i].stop {
				t.Fatalf("sign %d is %U in one list and %U in the other", i, x.Code, signs[i].char)
			}
			if !strings.Contains(body, x.Text[t2.Lang]) {
				t.Errorf("%s: %s is not explained", t2.Lang, x.Name["id"])
			}
			at := strings.Index(body, `advice-`+x.Advice+`" lang="ar"`)
			if at < last {
				t.Errorf("%s: %s is out of the order from stop to continue", t2.Lang, x.Name["id"])
			}
			last = at
		}
		if !strings.Contains(body, waqfText.Intro[t2.Lang]) || !strings.Contains(body, waqfText.Kinds[3].Text[t2.Lang]) || !strings.Contains(body, waqfText.More[5].Text[t2.Lang]) {
			t.Error(t2.Lang, "lacks a part")
		}
	}
	// Saktah is only where the small sin stands by itself, not on a letter.
	var at []quran.Key
	for _, p := range s.signPlaces()['\u06DC'] {
		at = append(at, p.ayah)
	}
	if !slices.Equal(at, []quran.Key{{Surah: 18, Ayah: 1}, {Surah: 36, Ayah: 52}, {Surah: 69, Ayah: 28}, {Surah: 75, Ayah: 27}, {Surah: 83, Ayah: 14}}) {
		t.Error(at)
	}
}
