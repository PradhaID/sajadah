package quran

import (
	"encoding/json"
	"fmt"
	"sort"
)

// Rules are the tajweed rules in the source, in a fixed order. Packs store the position in this list.
var Rules = []string{
	"ghunnah", "hamzat_wasl", "idghaam_ghunnah", "idghaam_mutajanisayn", "idghaam_mutaqaribayn", "idghaam_no_ghunnah",
	"idghaam_shafawi", "ikhfa", "ikhfa_shafawi", "iqlab", "lam_shamsiyyah", "madd_2", "madd_246", "madd_6",
	"madd_munfasil", "madd_muttasil", "qalqalah", "silent",
}

// Mark is one tajweed annotation: a rule on the code points Start up to, but not including, End.
type Mark struct{ Rule, Start, End int }

// MarshalJSON writes a mark as [rule, start, end].
func (m Mark) MarshalJSON() ([]byte, error) { return json.Marshal([3]int{m.Rule, m.Start, m.End}) }

// UnmarshalJSON reads a mark written by MarshalJSON.
func (m *Mark) UnmarshalJSON(data []byte) error {
	var v []int
	if err := json.Unmarshal(data, &v); err != nil {
		return err
	}
	if len(v) != 3 {
		return fmt.Errorf("a mark needs 3 numbers, got %d", len(v))
	}
	m.Rule, m.Start, m.End = v[0], v[1], v[2]
	return nil
}

// Reasons why a mark, or a place without one, needs a closer look by the reviewer.
const (
	Respelled = "respelled"    // the character is written differently in our text
	Crosses   = "crosses_sign" // a waqf, sajdah or section sign now stands inside the mark
	Longer    = "longer"       // the mark covers added characters for another reason
	Unmarked  = "unmarked"     // same spelling as Respelled places, but the source has no mark here
)

// Finding is something for the reviewer. The build changes nothing because of it.
type Finding struct {
	Kind  string `json:"kind"`
	Ayah  int    `json:"i"` // ayah index, from 0
	Rule  string `json:"rule,omitempty"`
	Start int    `json:"start"`
	End   int    `json:"end"`
}

// remapTajweed moves every mark from the old text to the new one. It fails if a single mark cannot be placed.
func remapTajweed(data []byte, old, now []Verse) ([][]Mark, []Finding, error) {
	var source []struct {
		Surah, Ayah int
		Annotations []struct {
			Rule       string
			Start, End int
		}
	}
	if err := json.Unmarshal(data, &source); err != nil {
		return nil, nil, fmt.Errorf("tajweed: %w", err)
	}
	if len(source) != len(now) || len(old) != len(now) {
		return nil, nil, fmt.Errorf("tajweed has %d ayat, old text %d, new text %d", len(source), len(old), len(now))
	}
	number := map[string]int{}
	for i, r := range Rules {
		number[r] = i
	}
	index := map[Key]int{}
	for i, v := range now {
		index[v.Key] = i
	}
	marks, findings := make([][]Mark, len(now)), []Finding{}
	for _, item := range source {
		key := Key{item.Surah, item.Ayah}
		i, ok := index[key]
		if !ok || marks[i] != nil {
			return nil, nil, fmt.Errorf("tajweed: %v is unknown or listed twice", key)
		}
		if old[i].Key != key {
			return nil, nil, fmt.Errorf("the two texts are in a different order at %v", key)
		}
		before, after := []rune(old[i].Text), []rune(now[i].Text)
		pos, respelled, err := align(before, after, splitWords[key])
		if err != nil {
			return nil, nil, fmt.Errorf("%v: %w", key, err)
		}
		marks[i] = []Mark{}
		marked := map[int]bool{}
		for _, a := range item.Annotations {
			rule, ok := number[a.Rule]
			if !ok {
				return nil, nil, fmt.Errorf("%v: unknown tajweed rule %q", key, a.Rule)
			}
			if a.Start < 0 || a.End > len(before) || a.Start >= a.End {
				return nil, nil, fmt.Errorf("%v: %s covers %d to %d, outside the ayah", key, a.Rule, a.Start, a.End)
			}
			m := Mark{rule, pos[a.Start], pos[a.End-1] + 1}
			marks[i] = append(marks[i], m)
			kind := ""
			for n := a.Start; n < a.End; n++ {
				marked[n] = true
				if respelled[n] {
					kind = Respelled
				}
			}
			if kind == "" && m.End-m.Start != a.End-a.Start {
				kind = Longer
				for _, r := range after[m.Start:m.End] {
					if isSign(r) {
						kind = Crosses
					}
				}
			}
			if kind != "" {
				findings = append(findings, Finding{kind, i, a.Rule, m.Start, m.End})
			}
		}
		for n, r := range before {
			if r == smallYeh && respelled[n] && !marked[n] {
				findings = append(findings, Finding{Unmarked, i, "", pos[n], pos[n] + 1})
			}
		}
		sort.Slice(marks[i], func(a, b int) bool {
			x, y := marks[i][a], marks[i][b]
			if x.Start != y.Start {
				return x.Start < y.Start
			}
			if x.End != y.End {
				return x.End < y.End
			}
			return x.Rule < y.Rule
		})
	}
	sort.Slice(findings, func(a, b int) bool {
		x, y := findings[a], findings[b]
		if x.Kind != y.Kind {
			return x.Kind < y.Kind
		}
		if x.Ayah != y.Ayah {
			return x.Ayah < y.Ayah
		}
		if x.Start != y.Start {
			return x.Start < y.Start
		}
		return x.Rule < y.Rule
	})
	return marks, findings, nil
}
