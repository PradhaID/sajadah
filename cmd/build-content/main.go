// Command build-content checks the pinned Quran sources and builds the content packs.
//
// Usage: go run ./cmd/build-content [-content content] [-build build]
//
// It writes build/core.json first. The page drawings are made from that file by content/tools/draw_pages.py.
// Without up-to-date drawings the build stops there and writes no packs.
//
// The manifest is not signed yet: a real signing key does not exist, and must never be stored in this project.
package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"log"
	"os"
	"path/filepath"

	"github.com/PradhaID/sajadah/internal/quran"
)

func main() {
	log.SetFlags(0)
	in, out := flag.String("content", "content", "folder with sources.json"), flag.String("build", "build", "folder for generated files")
	flag.Parse()
	if err := run(*in, *out); err != nil {
		log.Fatal("build stopped: ", err)
	}
}

func run(in, out string) error {
	src, err := quran.ReadSources(os.DirFS(in))
	if err != nil {
		return err
	}
	core, findings, err := quran.Build(src)
	if err != nil {
		return err
	}
	plain, err := quran.Encode(core)
	if err != nil {
		return err
	}
	pack, file, err := quran.MakePack("core", 1, plain)
	if err != nil {
		return err
	}
	if err := os.MkdirAll(filepath.Join(out, "content"), 0o755); err != nil {
		return err
	}
	if err := os.WriteFile(filepath.Join(out, "core.json"), plain, 0o644); err != nil {
		return err
	}
	colours, err := os.ReadFile(filepath.Join(in, "colours.json"))
	if err != nil {
		return err
	}
	packs, files := []quran.Pack{pack}, map[string][]byte{pack.File: file}
	for _, weight := range quran.Weights {
		raw, err := os.ReadFile(filepath.Join(out, "drawings", weight+".json"))
		if err != nil {
			return fmt.Errorf("%w\nrun: python3 content/tools/draw_pages.py, then build again", err)
		}
		drawings, err := quran.ReadDrawings(raw, colours, core, pack.Content)
		if err != nil {
			return fmt.Errorf("%s drawings: %w", weight, err)
		}
		if drawings.Weight != weight {
			return fmt.Errorf("%s.json holds the %q drawings", weight, drawings.Weight)
		}
		lines, err := drawings.EncodeLines()
		if err != nil {
			return err
		}
		p, data, err := quran.MakePack("pages-"+weight, 1, lines)
		if err != nil {
			return err
		}
		packs, files[p.File] = append(packs, p), data
	}
	translations, err := quran.Translations(src, core)
	if err != nil {
		return err
	}
	for _, t := range translations {
		plain, err := quran.Encode(t)
		if err != nil {
			return err
		}
		p, data, err := quran.MakePack("translation-"+t.ID, 1, plain)
		if err != nil {
			return err
		}
		packs, files[p.File] = append(packs, p), data
	}
	raw, err := os.ReadFile(filepath.Join(in, "lessons.json"))
	if err != nil {
		return err
	}
	lessons, err := quran.ReadLessons(raw, core)
	if err != nil {
		return err
	}
	if err := quran.CreditLessons(lessons, src.List); err != nil {
		return err
	}
	table, err := os.ReadFile(filepath.Join(in, "hijaiyah.json"))
	if err != nil {
		return err
	}
	if err := quran.FillDrills(lessons, table); err != nil {
		return err
	}
	if plain, err = quran.Encode(lessons); err != nil {
		return err
	}
	p, data, err := quran.MakePack("lessons", 1, plain)
	if err != nil {
		return err
	}
	packs, files[p.File] = append(packs, p), data
	manifest, err := quran.MakeManifest(packs)
	if err != nil {
		return err
	}
	review, err := json.MarshalIndent(findings, "", " ")
	if err != nil {
		return err
	}
	files["manifest.json"], files["findings.json"] = manifest, review
	for name, data := range files {
		if err := os.WriteFile(filepath.Join(out, "content", name), data, 0o644); err != nil {
			return err
		}
	}
	marks, kinds := 0, map[string]int{}
	for _, m := range core.Tajweed {
		marks += len(m)
	}
	for _, f := range findings {
		kinds[f.Kind]++
	}
	fmt.Printf("%d surahs, %d ayat, %d pages, %d tajweed marks placed, none left over\n", len(core.Surahs), len(core.Ayat), len(core.Pages), marks)
	fmt.Printf("for the reviewer: %v\n", kinds)
	for _, p := range packs {
		fmt.Printf("%s: %d KB\n", p.File, p.Size/1024)
	}
	fmt.Println("manifest is NOT signed; tajweed is NOT reviewed")
	return nil
}
