// Package quran reads the pinned Quran sources, checks them and builds the content that the website and app use.
//
// It never changes Quran text. All positions count Unicode code points in one exact text version.
package quran

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io/fs"
)

// Source describes one pinned file and where it came from.
type Source struct {
	Path    string `json:"path"`
	SHA256  string `json:"sha256"`
	Name    string `json:"name"`
	Version string `json:"version"`
	URL     string `json:"url"`
	Licence string `json:"licence"`
	Note    string `json:"note"`
}

// Sources holds the checked contents of every pinned file, by path.
type Sources struct {
	List  []Source
	Files map[string][]byte
}

// Hash returns the SHA-256 of data in hex.
func Hash(data []byte) string {
	sum := sha256.Sum256(data)
	return hex.EncodeToString(sum[:])
}

// ReadSources reads sources.json and every file it lists. It fails if a file changed, lacks its details,
// or is present in sources/ or layout/ without being listed.
func ReadSources(dir fs.FS) (*Sources, error) {
	raw, err := fs.ReadFile(dir, "sources.json")
	if err != nil {
		return nil, err
	}
	var list struct{ Files []Source }
	if err := json.Unmarshal(raw, &list); err != nil {
		return nil, fmt.Errorf("sources.json: %w", err)
	}
	out := &Sources{List: list.Files, Files: map[string][]byte{}}
	for _, s := range list.Files {
		if s.Name == "" || s.Version == "" || s.Licence == "" || s.SHA256 == "" {
			return nil, fmt.Errorf("%s: name, version, licence and checksum are required", s.Path)
		}
		data, err := fs.ReadFile(dir, s.Path)
		if err != nil {
			return nil, err
		}
		if got := Hash(data); got != s.SHA256 {
			return nil, fmt.Errorf("%s changed: checksum is %s, expected %s", s.Path, got, s.SHA256)
		}
		out.Files[s.Path] = data
	}
	for _, folder := range []string{"sources", "layout"} {
		err := fs.WalkDir(dir, folder, func(path string, d fs.DirEntry, err error) error {
			if err != nil || d.IsDir() || d.Name() == ".DS_Store" {
				return err
			}
			if _, ok := out.Files[path]; !ok {
				return fmt.Errorf("%s is not listed in sources.json", path)
			}
			return nil
		})
		if err != nil {
			return nil, err
		}
	}
	return out, nil
}
