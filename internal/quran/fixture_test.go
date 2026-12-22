package quran

import (
	"bytes"
	"encoding/json"
	"flag"
	"os"
	"strconv"
	"testing"
)

var update = flag.Bool("update", false, "rewrite the mobile app's test fixture")

// TestMobileFixture keeps the mobile app's word-to-ayah mapping equal to LineAyat. The fixture names the ayah of
// every drawn word on the required pages, for both weights. Run with -update after a content change.
func TestMobileFixture(t *testing.T) {
	r, err := OpenRelease(os.DirFS("../../build/content"))
	if err != nil {
		t.Skipf("no built content: %v", err)
	}
	out := map[string]map[string][][]string{}
	for _, weight := range Weights {
		out[weight] = map[string][][]string{}
		for _, page := range []int{1, 2, 19, 50, 187, 226, 236, 293, 440, 604} {
			lines, err := r.Pages[weight].Page(page)
			if err != nil {
				t.Fatal(err)
			}
			var keys [][]string
			for n, l := range lines {
				row := []string{}
				for _, k := range r.LineAyat(r.Core.Lines[page-1][n], len(l.Words)) {
					row = append(row, k.String())
				}
				keys = append(keys, row)
			}
			out[weight][strconv.Itoa(page)] = keys
		}
	}
	want, err := json.Marshal(out)
	if err != nil {
		t.Fatal(err)
	}
	want = append(want, '\n')
	const path = "../../mobile/test/fixtures/line_ayat.json"
	if *update {
		if err := os.WriteFile(path, want, 0o644); err != nil {
			t.Fatal(err)
		}
	}
	if got, err := os.ReadFile(path); err != nil || !bytes.Equal(got, want) {
		t.Fatalf("%s is missing or stale: run go test ./internal/quran -run TestMobileFixture -update", path)
	}
}
