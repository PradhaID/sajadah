package quran

import (
	"bytes"
	"encoding/xml"
	"fmt"
	"strconv"
	"strings"
	"unicode/utf8"
)

// Fixed size of the Quran in this edition.
const (
	Surahs = 114
	Ayat   = 6236
	Pages  = 604
)

// Key names one ayah.
type Key struct{ Surah, Ayah int }

func (k Key) String() string { return fmt.Sprintf("%d:%d", k.Surah, k.Ayah) }

// Less orders ayat as in the Quran.
func (k Key) Less(o Key) bool {
	return k.Surah < o.Surah || k.Surah == o.Surah && k.Ayah < o.Ayah
}

// Verse is one ayah exactly as in the source file.
type Verse struct {
	Key  Key
	Text string
}

// ParseText reads a Tanzil "surah|ayah|text" file. It returns the ayat untouched, and the notice Tanzil requires.
func ParseText(data []byte) (verses []Verse, notice string, err error) {
	if !utf8.Valid(data) {
		return nil, "", fmt.Errorf("text is not valid UTF-8")
	}
	var note []string
	for n, line := range strings.Split(string(bytes.TrimPrefix(data, []byte("\ufeff"))), "\n") {
		line = strings.TrimSuffix(line, "\r")
		if line == "" {
			continue
		}
		if strings.HasPrefix(line, "#") {
			note = append(note, line)
			continue
		}
		parts := strings.Split(line, "|")
		if len(parts) != 3 || parts[2] == "" {
			return nil, "", fmt.Errorf("line %d is not surah|ayah|text", n+1)
		}
		surah, err1 := strconv.Atoi(parts[0])
		ayah, err2 := strconv.Atoi(parts[1])
		if err1 != nil || err2 != nil {
			return nil, "", fmt.Errorf("line %d has no ayah number", n+1)
		}
		verses = append(verses, Verse{Key{surah, ayah}, parts[2]})
	}
	if len(note) == 0 {
		return nil, "", fmt.Errorf("the copyright notice is missing")
	}
	return verses, strings.Join(note, "\n"), nil
}

// Surah is one chapter with its names from the Tanzil metadata.
type Surah struct {
	Number     int    `json:"n"`
	Ayat       int    `json:"ayat"`
	Start      int    `json:"start"` // index of its first ayah, from 0
	Arabic     string `json:"arabic"`
	Latin      string `json:"latin"`
	English    string `json:"english"`
	Indonesian string `json:"indonesian"` // meaning of the name, from Indonesian Wikipedia
	Place      string `json:"place"`
	Order      int    `json:"order"` // order of revelation
}

// Sajda is an ayah with a prostration.
type Sajda struct {
	Index int    `json:"i"` // ayah index, from 0
	Type  string `json:"type"`
}

type meta struct {
	Suras []struct {
		Index int    `xml:"index,attr"`
		Ayas  int    `xml:"ayas,attr"`
		Start int    `xml:"start,attr"`
		Name  string `xml:"name,attr"`
		TName string `xml:"tname,attr"`
		EName string `xml:"ename,attr"`
		Type  string `xml:"type,attr"`
		Order int    `xml:"order,attr"`
	} `xml:"suras>sura"`
	Juz    []mark `xml:"juzs>juz"`
	Hizb   []mark `xml:"hizbs>quarter"`
	Pages  []mark `xml:"pages>page"`
	Sajdas []struct {
		mark
		Type string `xml:"type,attr"`
	} `xml:"sajdas>sajda"`
}

type mark struct {
	Index int `xml:"index,attr"`
	Sura  int `xml:"sura,attr"`
	Aya   int `xml:"aya,attr"`
}

func parseMeta(data []byte) (*meta, error) {
	var m meta
	if err := xml.Unmarshal(data, &m); err != nil {
		return nil, fmt.Errorf("metadata: %w", err)
	}
	return &m, nil
}
