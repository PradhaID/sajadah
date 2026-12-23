package quran

import (
	"fmt"
	"regexp"
	"strconv"
	"strings"
)

type meaning struct {
	name    string // as Indonesian readers write it, e.g. in search engines
	meaning string
	ayat    int
}

var wikiLink = regexp.MustCompile(`\[\[(?:[^\]|]*\|)?([^\]|]*)\]\]`)

// parseMeanings reads the Indonesian meaning of each surah name from the surah table of Indonesian Wikipedia's
// "Surah" article: rows of number, name, Arabic name, meaning, ayat, place and order. A wiki link shows its text;
// any other markup in a meaning is refused rather than guessed at.
func parseMeanings(data []byte) ([]meaning, error) {
	text := string(data)
	start := strings.Index(text, "!style=\"color:#ffffff; background-color:#007f00;\" |Arti Nama")
	if start < 0 {
		return nil, fmt.Errorf("surah meanings: the table was not found")
	}
	end := strings.Index(text[start:], "\n|}")
	if end < 0 {
		return nil, fmt.Errorf("surah meanings: the table does not end")
	}
	var out []meaning
	for _, row := range strings.Split(text[start:start+end], "\n|-")[1:] {
		var cells []string
		for _, line := range strings.Split(strings.TrimSpace(row), "\n") {
			if c, ok := strings.CutPrefix(line, "|"); ok {
				cells = append(cells, strings.TrimSpace(c))
			}
		}
		if len(cells) != 7 {
			return nil, fmt.Errorf("surah meanings: row %d has %d cells", len(out)+1, len(cells))
		}
		if n, err := strconv.Atoi(cells[0]); err != nil || n != len(out)+1 {
			return nil, fmt.Errorf("surah meanings: row %d is numbered %q", len(out)+1, cells[0])
		}
		m := wikiLink.ReplaceAllString(cells[3], "$1")
		if m == "" || strings.ContainsAny(m, "[]{}<>|=") || strings.Contains(m, "''") {
			return nil, fmt.Errorf("surah meanings: surah %d has markup left: %q", len(out)+1, m)
		}
		ayat, err := strconv.Atoi(cells[4])
		if err != nil {
			return nil, fmt.Errorf("surah meanings: surah %d ayat %q", len(out)+1, cells[4])
		}
		name, ok := strings.CutPrefix(wikiLink.ReplaceAllString(cells[1], "$1"), "Surah ")
		if !ok || name == "" || strings.ContainsAny(name, "[]{}<>|=") || strings.Contains(name, "''") {
			return nil, fmt.Errorf("surah meanings: surah %d has markup left: %q", len(out)+1, name)
		}
		out = append(out, meaning{name, m, ayat})
	}
	if len(out) != 114 {
		return nil, fmt.Errorf("surah meanings: %d rows, want 114", len(out))
	}
	return out, nil
}

// IndonesianNames reads the surah names as Indonesian Wikipedia writes them. The core pack does not hold them.
func IndonesianNames(article []byte) ([]string, error) {
	rows, err := parseMeanings(article)
	var names []string
	for _, r := range rows {
		names = append(names, r.name)
	}
	return names, err
}
