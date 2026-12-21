package quran

import (
	"bytes"
	"encoding/csv"
	"fmt"
	"regexp"
	"slices"
	"strconv"
	"strings"
)

const translationFolder = "sources/translations/"

// Translation is one QuranEnc translation, word for word. Its terms require showing the name, publisher, source and
// version, and forbid any change. Notes belong to it and must be reachable wherever the text is shown.
type Translation struct {
	Format    int      `json:"format"`
	ID        string   `json:"id"`
	Language  string   `json:"language"` // "id" or "en"
	Name      string   `json:"name"`
	Publisher string   `json:"publisher"`
	Version   string   `json:"version"`
	URL       string   `json:"url"`
	SHA256    string   `json:"source_sha256"`
	Notice    string   `json:"notice"` // the file's own information block
	Ayat      []string `json:"ayat"`   // in the order of the core pack, with note numbers such as [3]
	Notes     []string `json:"notes"`  // footnotes of each ayah, each starting with its number, or ""
}

var languages = map[string]string{"Indonesian": "id", "English": "en"}

// Translations reads every pinned translation.
func Translations(src *Sources, core *Core) ([]*Translation, error) {
	var out []*Translation
	for _, s := range src.List {
		if !strings.HasPrefix(s.Path, translationFolder) {
			continue
		}
		t, err := parseTranslation(src.Files[s.Path], core)
		if err != nil {
			return nil, fmt.Errorf("%s: %w", s.Path, err)
		}
		if !strings.Contains(t.Notice, "(v"+s.Version+"-") || !strings.HasSuffix(s.URL, "/"+t.ID) {
			return nil, fmt.Errorf("%s is not version %s of %s", s.Path, s.Version, s.URL)
		}
		t.Name, t.Publisher, t.Version, t.URL, t.SHA256 = s.Name, s.Note, s.Version, s.URL, s.SHA256
		out = append(out, t)
	}
	return out, nil
}

var (
	noteMark  = regexp.MustCompile(`\[(\d+)\]`)
	noteStart = regexp.MustCompile(`(?m)^\s*\[(\d+)\]`)
)

func parseTranslation(data []byte, core *Core) (*Translation, error) {
	r := csv.NewReader(bytes.NewReader(data))
	r.FieldsPerRecord = 5
	rows, err := r.ReadAll()
	if err != nil {
		return nil, err
	}
	if len(rows) != Ayat+2 || !slices.Equal(rows[1], []string{"id", "sura", "aya", "translation", "footnotes"}) {
		return nil, fmt.Errorf("%d rows, or other columns than expected", len(rows))
	}
	t := &Translation{Format: 1, Notice: rows[0][0]}
	for line := range strings.Lines(t.Notice) {
		if v, ok := strings.CutPrefix(strings.TrimSpace(line), "# Translation ID: "); ok {
			t.ID = v
		}
		if v, ok := strings.CutPrefix(strings.TrimSpace(line), "# Language: "); ok {
			t.Language = languages[v]
		}
	}
	if t.ID == "" || t.Language == "" {
		return nil, fmt.Errorf("the information block names no known translation and language")
	}
	i := 0
	for _, s := range core.Surahs {
		for a := 1; a <= s.Ayat; a++ {
			row := rows[i+2]
			if row[0] != strconv.Itoa(i+1) || row[1] != strconv.Itoa(s.Number) || row[2] != strconv.Itoa(a) {
				return nil, fmt.Errorf("row %d is %s:%s, expected %d:%d", i+1, row[1], row[2], s.Number, a)
			}
			if strings.TrimSpace(row[3]) == "" {
				return nil, fmt.Errorf("%d:%d is empty", s.Number, a)
			}
			if !slices.Equal(numbers(noteMark, row[3]), numbers(noteStart, row[4])) {
				return nil, fmt.Errorf("%d:%d: the notes do not match the numbers in the text", s.Number, a)
			}
			t.Ayat, t.Notes = append(t.Ayat, row[3]), append(t.Notes, row[4])
			i++
		}
	}
	return t, nil
}

// numbers lists the note numbers in s, in order and once each.
func numbers(pattern *regexp.Regexp, s string) []string {
	var out []string
	for _, m := range pattern.FindAllStringSubmatch(s, -1) {
		out = append(out, m[1])
	}
	slices.Sort(out)
	return slices.Compact(out)
}
