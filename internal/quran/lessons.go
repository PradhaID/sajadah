package quran

import (
	"encoding/json"
	"fmt"
	"regexp"
	"slices"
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
			for _, rule := range l.Rules {
				if !slices.Contains(core.Rules, rule) {
					return nil, fmt.Errorf("lessons: %s names an unknown rule %q", l.Slug, rule)
				}
			}
		}
	}
	return levels, nil
}
