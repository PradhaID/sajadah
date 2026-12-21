package quran

import (
	"bytes"
	"crypto/ed25519"
	"encoding/json"
	"os"
	"reflect"
	"strings"
	"testing"
	"testing/fstest"
)

const textFile = "sources/quran-uthmani-1.1.txt"

func load(t *testing.T) *Sources {
	t.Helper()
	src, err := ReadSources(os.DirFS("../../content"))
	if err != nil {
		t.Fatal(err)
	}
	return src
}

func build(t *testing.T) (*Core, []Finding) {
	t.Helper()
	core, findings, err := Build(load(t))
	if err != nil {
		t.Fatal(err)
	}
	return core, findings
}

func TestCounts(t *testing.T) {
	core, findings := build(t)
	marks := 0
	for _, m := range core.Tajweed {
		marks += len(m)
	}
	kinds := map[string]int{}
	for _, f := range findings {
		kinds[f.Kind]++
	}
	if len(core.Surahs) != 114 || len(core.Ayat) != 6236 || len(core.Pages) != 604 || marks != 60057 {
		t.Errorf("got %d surahs, %d ayat, %d pages, %d marks", len(core.Surahs), len(core.Ayat), len(core.Pages), marks)
	}
	if want := map[string]int{Respelled: 34, Crosses: 740, Unmarked: 4}; !reflect.DeepEqual(kinds, want) {
		t.Errorf("findings: got %v, want %v", kinds, want)
	}
	if core.Reviewed {
		t.Error("the tajweed must not claim to be reviewed")
	}
}

// Every mark must cover the same characters as in the source, apart from signs, added tatweels and the one respelling.
func TestMarksCoverSameLetters(t *testing.T) {
	src := load(t)
	core, _ := build(t)
	old, _, err := ParseText(src.Files["sources/quran-uthmani-1.0.2.txt"])
	if err != nil {
		t.Fatal(err)
	}
	var items []struct {
		Surah, Ayah int
		Annotations []struct {
			Rule       string
			Start, End int
		}
	}
	if err := json.Unmarshal(src.Files["sources/tajweed-cpfair.json"], &items); err != nil {
		t.Fatal(err)
	}
	plain := func(s string) string {
		var b strings.Builder
		for _, r := range s {
			switch {
			case isSign(r) || r == tatweel || r == ' ':
			case r == highYeh:
				b.WriteRune(smallYeh)
			default:
				b.WriteRune(r)
			}
		}
		return b.String()
	}
	for _, item := range items {
		i := core.Surahs[item.Surah-1].Start + item.Ayah - 1
		want, got := map[string]int{}, map[string]int{}
		for _, a := range item.Annotations {
			want[a.Rule+" "+plain(string([]rune(old[i].Text)[a.Start:a.End]))]++
		}
		for _, m := range core.Tajweed[i] {
			got[Rules[m.Rule]+" "+plain(string([]rune(core.Ayat[i])[m.Start:m.End]))]++
		}
		if !reflect.DeepEqual(want, got) {
			t.Fatalf("%d:%d: marks cover other letters", item.Surah, item.Ayah)
		}
	}
}

func TestChangedSourceStopsBuild(t *testing.T) {
	src := load(t)
	files := fstest.MapFS{}
	list, err := os.ReadFile("../../content/sources.json")
	if err != nil {
		t.Fatal(err)
	}
	files["sources.json"] = &fstest.MapFile{Data: list}
	for path, data := range src.Files {
		files[path] = &fstest.MapFile{Data: data}
	}
	if _, err := ReadSources(files); err != nil {
		t.Fatal("unchanged copy was refused:", err)
	}
	changed := bytes.Clone(src.Files[textFile])
	changed[500] ^= 1
	files[textFile] = &fstest.MapFile{Data: changed}
	if _, err := ReadSources(files); err == nil {
		t.Error("a changed source was accepted")
	}
	files[textFile] = &fstest.MapFile{Data: src.Files[textFile]}
	files["sources/extra.txt"] = &fstest.MapFile{Data: []byte("x")}
	if _, err := ReadSources(files); err == nil {
		t.Error("an unlisted source was accepted")
	}
}

func TestCheckFindsDamage(t *testing.T) {
	source := load(t).Files[textFile]
	for name, damage := range map[string]func(*Core){
		"changed letter":       func(c *Core) { r := []rune(c.Ayat[300]); r[3], r[4] = r[4], r[3]; c.Ayat[300] = string(r) },
		"missing ayah":         func(c *Core) { c.Ayat = c.Ayat[:6235] },
		"mark outside ayah":    func(c *Core) { c.Tajweed[0][0].End = 999 },
		"empty mark":           func(c *Core) { c.Tajweed[0][0].End = c.Tajweed[0][0].Start },
		"moved page":           func(c *Core) { c.Pages[100]++ },
		"wrong basmala length": func(c *Core) { c.Basmala[1]-- },
		"missing line":         func(c *Core) { c.Lines[50] = c.Lines[50][:14] },
		"line order":           func(c *Core) { c.Lines[50][3], c.Lines[50][4] = c.Lines[50][4], c.Lines[50][3] },
	} {
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			core, _ := build(t)
			damage(core)
			if core.Check(source) == nil {
				t.Error("not noticed")
			}
		})
	}
}

func TestAlignRefusesUnknownDifference(t *testing.T) {
	for _, pair := range [][2]string{{"ab", "ac"}, {"ab", "a"}, {"a", "ab"}, {"ab", "a b"}} {
		if _, _, err := align([]rune(pair[0]), []rune(pair[1]), false); err == nil {
			t.Errorf("%q and %q were accepted as the same text", pair[0], pair[1])
		}
	}
}

func TestPack(t *testing.T) {
	core, _ := build(t)
	again, _ := build(t)
	c1, err1 := Encode(core)
	c2, err2 := Encode(again)
	if err1 != nil || err2 != nil {
		t.Fatal(err1, err2)
	}
	p1, f1, err1 := MakePack("core", 1, c1)
	p2, f2, err2 := MakePack("core", 1, c2)
	if err1 != nil || err2 != nil {
		t.Fatal(err1, err2)
	}
	if p1 != p2 || !bytes.Equal(f1, f2) {
		t.Error("two builds differ")
	}
	var back Core
	plain, err := OpenPack(p1, f1)
	if err != nil {
		t.Fatal(err)
	}
	if err := json.Unmarshal(plain, &back); err != nil {
		t.Fatal(err)
	}
	if !reflect.DeepEqual(*core, back) {
		t.Error("the pack reads back differently")
	}
	if err := back.Check(load(t).Files[textFile]); err != nil {
		t.Error(err)
	}
	bad := bytes.Clone(f1)
	bad[len(bad)/2] ^= 1
	for _, file := range [][]byte{bad, f1[:len(f1)-10]} {
		if _, err := OpenPack(p1, file); err == nil {
			t.Error("a damaged pack was accepted")
		}
	}
}

func TestManifestSignature(t *testing.T) {
	public, private, err := ed25519.GenerateKey(nil) // thrown away after the test
	if err != nil {
		t.Fatal(err)
	}
	data, err := MakeManifest([]Pack{{Name: "core", Content: "x"}})
	if err != nil {
		t.Fatal(err)
	}
	sig := ed25519.Sign(private, data)
	if _, err := ReadManifest(data, sig, public); err != nil {
		t.Error(err)
	}
	if _, err := ReadManifest(append(bytes.Clone(data), ' '), sig, public); err == nil {
		t.Error("a changed manifest was accepted")
	}
	if _, err := ReadManifest(data, sig, nil); err == nil {
		t.Error("a missing key was accepted")
	}
}
