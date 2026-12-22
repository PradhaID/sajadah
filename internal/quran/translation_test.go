package quran

import (
	"bytes"
	"testing"
)

func TestTranslations(t *testing.T) {
	src := load(t)
	core, _ := build(t)
	list, err := Translations(src, core)
	if err != nil {
		t.Fatal(err)
	}
	// The first of each language is its standard one.
	if len(list) != 5 || list[0].ID != "indonesian_affairs" || list[1].ID != "english_saheeh" {
		t.Fatalf("got %d translations", len(list))
	}
	for _, tr := range list {
		if len(tr.Ayat) != Ayat || len(tr.Notes) != Ayat || tr.Publisher == "" || tr.Version == "" {
			t.Errorf("%s is incomplete", tr.ID)
		}
	}
	file := src.Files["sources/translations/indonesian_affairs_v1.0.1-csv.1.csv"]
	for name, damaged := range map[string][]byte{
		"missing ayah":   bytes.Replace(file, []byte("\r\n6233,"), []byte("\r\n9,"), 1),
		"swapped number": bytes.Replace(file, []byte("\r\n3,1,3,"), []byte("\r\n3,1,4,"), 1),
		"lost note":      bytes.Replace(file, []byte(`"[2] Jalan`), []byte(`"Jalan`), 1),
		"cut file":       file[:len(file)-200],
	} {
		if bytes.Equal(damaged, file) {
			t.Fatalf("%s: the test changed nothing", name)
		}
		if _, err := parseTranslation(damaged, core); err == nil {
			t.Errorf("%s was not noticed", name)
		}
	}
}
