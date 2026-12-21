package quran

import (
	"bytes"
	"compress/gzip"
	"crypto/ed25519"
	"encoding/json"
	"fmt"
	"io"
)

// MaxPack limits how much a pack may unpack to, so a damaged or hostile file cannot fill the memory.
const MaxPack = 64 << 20

// Pack describes one downloadable file.
type Pack struct {
	Name    string `json:"name"`
	File    string `json:"file"`
	Size    int    `json:"size"`   // bytes to download
	SHA256  string `json:"sha256"` // of the file
	MinApp  int    `json:"min_app"`
	Content string `json:"content_sha256"` // of the unpacked content
}

// Manifest lists the packs of one release. Its version depends only on their contents.
type Manifest struct {
	Format  int    `json:"format"`
	Version string `json:"version"`
	Packs   []Pack `json:"packs"`
}

// Encode writes v as compact JSON, always the same way.
func Encode(v any) ([]byte, error) {
	var out bytes.Buffer
	enc := json.NewEncoder(&out)
	enc.SetEscapeHTML(false)
	err := enc.Encode(v)
	return out.Bytes(), err
}

// MakePack compresses content made by Encode or EncodeLines. The same content always gives the same bytes.
func MakePack(name string, minApp int, plain []byte) (Pack, []byte, error) {
	var file bytes.Buffer
	z, err := gzip.NewWriterLevel(&file, gzip.BestCompression) // the header holds no name and no time
	if err != nil {
		return Pack{}, nil, err
	}
	if _, err := z.Write(plain); err != nil {
		return Pack{}, nil, err
	}
	if err := z.Close(); err != nil {
		return Pack{}, nil, err
	}
	content := Hash(plain)
	return Pack{name, fmt.Sprintf("%s-%s.json.gz", name, content[:12]), file.Len(), Hash(file.Bytes()), minApp, content}, file.Bytes(), nil
}

// MakeManifest lists packs and names the release after their contents.
func MakeManifest(packs []Pack) ([]byte, error) {
	var all bytes.Buffer
	for _, p := range packs {
		fmt.Fprintln(&all, p.Name, p.Content)
	}
	out, err := json.MarshalIndent(Manifest{1, Hash(all.Bytes())[:12], packs}, "", "  ")
	return append(out, '\n'), err
}

// ReadManifest checks the signature before it reads anything else.
func ReadManifest(data, signature []byte, key ed25519.PublicKey) (*Manifest, error) {
	if len(key) != ed25519.PublicKeySize || !ed25519.Verify(key, data, signature) {
		return nil, fmt.Errorf("the manifest signature is wrong")
	}
	var m Manifest
	if err := json.Unmarshal(data, &m); err != nil {
		return nil, err
	}
	if m.Format != 1 {
		return nil, fmt.Errorf("unknown manifest format %d", m.Format)
	}
	return &m, nil
}

// OpenPack checks a downloaded file against the manifest and returns its content.
func OpenPack(p Pack, file []byte) ([]byte, error) {
	if len(file) != p.Size || Hash(file) != p.SHA256 {
		return nil, fmt.Errorf("%s is damaged or incomplete", p.File)
	}
	z, err := gzip.NewReader(bytes.NewReader(file))
	if err != nil {
		return nil, err
	}
	plain, err := io.ReadAll(io.LimitReader(z, MaxPack+1))
	if err != nil {
		return nil, err
	}
	if len(plain) > MaxPack || Hash(plain) != p.Content {
		return nil, fmt.Errorf("%s has unexpected content", p.File)
	}
	return plain, nil
}
