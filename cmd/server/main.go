// Command server runs the website from the packs made by cmd/build-content.
//
// Usage: go run ./cmd/server [-addr localhost:8080] [-content build/content]
//
// In production, set PORT or -addr :8080, and serve it behind a proxy that adds HTTPS.
package main

import (
	"context"
	"errors"
	"flag"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/PradhaID/quran-tajweed/internal/quran"
	"github.com/PradhaID/quran-tajweed/internal/web"
)

func main() {
	defaultAddr := "localhost:8080"
	if port := os.Getenv("PORT"); port != "" { // as most hosts set it
		defaultAddr = ":" + port
	}
	addr := flag.String("addr", defaultAddr, "address to listen on; PORT sets the port on all addresses")
	dir := flag.String("content", "build/content", "folder with manifest.json")
	flag.Parse()
	start := time.Now()
	release, err := quran.OpenRelease(os.DirFS(*dir))
	if err != nil {
		log.Fatal(err)
	}
	handler, err := web.New(release)
	if err != nil {
		log.Fatal(err)
	}
	server := &http.Server{Addr: *addr, Handler: handler, ReadHeaderTimeout: 5 * time.Second, ReadTimeout: 10 * time.Second, WriteTimeout: 30 * time.Second, IdleTimeout: 2 * time.Minute, MaxHeaderBytes: 32 << 10}
	stop, cancel := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer cancel()
	go func() {
		<-stop.Done()
		ctx, done := context.WithTimeout(context.Background(), 10*time.Second)
		defer done()
		server.Shutdown(ctx)
	}()
	log.Printf("content %s ready in %v; listening on http://%s", release.Version, time.Since(start).Round(time.Millisecond), *addr)
	if err := server.ListenAndServe(); !errors.Is(err, http.ErrServerClosed) {
		log.Fatal(err)
	}
}
