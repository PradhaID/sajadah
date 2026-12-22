package quran

import (
	"encoding/json"
	"fmt"
	"regexp"
	"slices"
	"strings"
	"unicode"
)

// Level is a group of lessons. Titles are given by language.
type Level struct {
	Slug    string            `json:"slug"`
	Title   map[string]string `json:"title"`
	About   map[string]string `json:"about"`
	Lessons []Lesson          `json:"lessons"`
}

// Lesson names the tajweed rules it is about. Its examples come from the marks in the core pack, never from typed text.
type Lesson struct {
	Slug  string            `json:"slug"`
	Title map[string]string `json:"title"`
	Rules []string          `json:"rules"`
	// Explain is the lesson's explanation, adapted from pinned articles and not yet reviewed by a teacher.
	Explain []Explanation `json:"explain,omitempty"`
	// Signs shows the waqf signs printed in the text, each with examples, as on the waqf page.
	Signs bool `json:"signs,omitempty"`
}

// Explanation is one block of a lesson's explanation in both languages, with the recorded sources it is adapted
// from. Translated names the language, if any, that was translated from the other's source rather than adapted
// from an article in its own language. Credits are filled in from the sources list when the content is built.
type Explanation struct {
	ID         string   `json:"id"`
	EN         string   `json:"en"`
	From       []string `json:"from"`
	Translated string   `json:"translated"`
	Credits    []Credit `json:"credits,omitempty"`
}

var slug = regexp.MustCompile(`^[a-z0-9]+(-[a-z0-9]+)*$`)

// ReadLessons reads and checks the list of lessons.
func ReadLessons(data []byte, core *Core) ([]Level, error) {
	var levels []Level
	if err := json.Unmarshal(data, &levels); err != nil {
		return nil, err
	}
	seen := map[string]bool{}
	check := func(path, last string, texts ...map[string]string) error {
		if !slug.MatchString(last) || seen[path] {
			return fmt.Errorf("lessons: bad or repeated address %q", path)
		}
		seen[path] = true
		for _, t := range texts {
			if t["en"] == "" || t["id"] == "" {
				return fmt.Errorf("lessons: %s lacks text in a language", path)
			}
		}
		return nil
	}
	for _, level := range levels {
		if err := check(level.Slug, level.Slug, level.Title, level.About); err != nil {
			return nil, err
		}
		if len(level.Lessons) == 0 {
			return nil, fmt.Errorf("lessons: %s is empty", level.Slug)
		}
		for _, l := range level.Lessons {
			if err := check(level.Slug+"/"+l.Slug, l.Slug, l.Title); err != nil {
				return nil, err
			}
			for _, x := range l.Explain {
				if err := checkExplanation(x); err != nil {
					return nil, fmt.Errorf("lessons: %s: %w", l.Slug, err)
				}
			}
			for _, rule := range l.Rules {
				if !slices.Contains(core.Rules, rule) {
					return nil, fmt.Errorf("lessons: %s names an unknown rule %q", l.Slug, rule)
				}
			}
		}
	}
	return levels, nil
}

// checkExplanation refuses a block without both languages or sources, and any Arabic word in it: Quran text and
// examples come only from the pinned Quran text, by ayah reference. A single letter standing alone is allowed.
func checkExplanation(x Explanation) error {
	if strings.TrimSpace(x.ID) == "" || strings.TrimSpace(x.EN) == "" || len(x.From) == 0 {
		return fmt.Errorf("an explanation lacks a language or a source")
	}
	if x.Translated != "" && x.Translated != "id" && x.Translated != "en" {
		return fmt.Errorf("an explanation says it translated %q", x.Translated)
	}
	for _, text := range []string{x.ID, x.EN} {
		run := 0
		for _, r := range text {
			if unicode.Is(unicode.Arabic, r) && !unicode.Is(unicode.Mn, r) {
				if run++; run > 1 {
					return fmt.Errorf("an explanation has Arabic words in it: %q", text)
				}
			} else if !unicode.Is(unicode.Mn, r) {
				run = 0
			}
		}
	}
	return nil
}

// CreditLessons fills in each explanation's credits from the sources list, and refuses a source that is not on it.
func CreditLessons(levels []Level, list []Source) error {
	byPath := map[string]Source{}
	for _, s := range list {
		byPath[s.Path] = s
	}
	for _, level := range levels {
		for _, l := range level.Lessons {
			for i := range l.Explain {
				x := &l.Explain[i]
				x.Credits = nil
				for _, p := range x.From {
					s, ok := byPath[p]
					if !ok || s.URL == "" || s.Licence == "" {
						return fmt.Errorf("lessons: %s cites %q, which is not a recorded source with a link and licence", l.Slug, p)
					}
					x.Credits = append(x.Credits, Credit{s.Name, s.Version, s.URL, s.Licence})
				}
			}
		}
	}
	return nil
}
