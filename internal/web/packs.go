package web

import (
	"bytes"
	"net/http"
	"time"
)

// packRoutes serves the content packs to the app: /packs/manifest.json and each file it names, nothing else.
// Pack names hold their hash, so they never change and may be cached for good; the manifest is checked every time.
// http.ServeContent answers Range requests, so an interrupted download can resume.
func (s *Server) packRoutes() {
	built := time.Unix(0, 0)
	s.mux.HandleFunc("GET /packs/manifest.json", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Cache-Control", "no-cache")
		http.ServeContent(w, r, "", built, bytes.NewReader(s.release.Manifest))
	})
	s.mux.HandleFunc("GET /packs/{file}", func(w http.ResponseWriter, r *http.Request) {
		file, ok := s.release.Files[r.PathValue("file")]
		if !ok {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "application/gzip")
		w.Header().Set("Cache-Control", "public, max-age=31536000, immutable")
		http.ServeContent(w, r, "", built, bytes.NewReader(file))
	})
}
