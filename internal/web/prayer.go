package web

import (
	"fmt"
	"net/http"
	"regexp"
	"strings"
	"time"

	"github.com/PradhaID/sajadah/internal/prayer"
)

// Prayer times (decision 0015). Each city has a page with its times written in it, for readers without the script, search
// engines and AI assistants. A reader's own location is used only in the browser (src/prayer.ts).

type prayerCity struct {
	prayer.City
	Next string // two of today's times, for the list
}

type prayerIsland struct {
	Name   string
	Cities []prayerCity
}

type prayerDay struct {
	Label string
	Times []string
}

type prayerData struct {
	City    *prayer.City
	Known   string // the city with its other everyday name, if any
	Date    string // 2026-12-23, by the city's clock
	Long    string
	Today   []prayerDay // one for each time: its name and hour
	Days    []prayerDay
	Islands []prayerIsland
	Names   string
	Methods [][2]string
}

var (
	months   = strings.Fields("Januari Februari Maret April Mei Juni Juli Agustus September Oktober November Desember")
	weekdays = strings.Fields("Minggu Senin Selasa Rabu Kamis Jumat Sabtu")
)

func (t *Words) date(d time.Time) string {
	if t.Lang == "id" {
		return fmt.Sprintf("%s, %d %s %d", weekdays[d.Weekday()], d.Day(), months[d.Month()-1], d.Year())
	}
	return d.Format("Monday, 2 January 2006")
}

func (t *Words) shortDate(d time.Time) string {
	if t.Lang == "id" {
		return fmt.Sprintf("%s, %d %s", weekdays[d.Weekday()][:3], d.Day(), months[d.Month()-1][:3])
	}
	return d.Format("Mon, 2 Jan")
}

func hours(d prayer.Day) (out []string) {
	for _, at := range d {
		out = append(out, at.Format("15:04"))
	}
	return out
}

func (s *Server) prayerData(t *Words) prayerData {
	return prayerData{Names: strings.Join(t.Prayers, ","), Methods: [][2]string{
		{"kemenag", "Kemenag / SIHAT (Indonesia): 20° / 18°"}, {"mwl", "Muslim World League (MWL): 18° / 17°"},
		{"isna", "ISNA (North America): 15° / 15°"}, {"egypt", "Egyptian General Authority of Survey: 19.5° / 17.5°"},
		{"makkah", "Umm al-Qura University, Makkah: 18.5° / +90 min"}, {"karachi", "University of Islamic Sciences, Karachi: 18° / 18°"},
		{"tehran", "Institute of Geophysics, University of Tehran: 17.7° / 14°"},
	}}
}

func (s *Server) prayerTimes(t *Words) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		data := s.prayerData(t)
		for n, name := range prayer.Islands {
			island := prayerIsland{Name: name[t.Lang]}
			for _, c := range prayer.Cities {
				if c.Island == n {
					now := s.now().In(c.Location())
					at := hours(prayer.Times(c, now.Year(), now.Month(), now.Day()))
					island.Cities = append(island.Cities, prayerCity{c, fmt.Sprintf("%s %s · %s %s", t.Prayers[prayer.Fajr], at[prayer.Fajr], t.Prayers[prayer.Maghrib], at[prayer.Maghrib])})
				}
			}
			data.Islands = append(data.Islands, island)
		}
		s.show(w, r, "prayer.html", t, "/prayer-times", view{Title: t.PrayerTitle + " | " + t.Site, Description: t.PrayerAbout,
			Crumbs: []link{{"/prayer-times", t.PrayerTimes}}, Subject: map[string]any{"@type": "CollectionPage", "name": t.PrayerTitle}, Data: data})
	}
}

func (s *Server) prayerCity(t *Words) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		slug := r.PathValue("city")
		for _, c := range prayer.Cities {
			if c.Slug != slug {
				continue
			}
			now := s.now().In(c.Location())
			data := s.prayerData(t)
			data.City, data.Known, data.Date, data.Long = &c, c.Name, now.Format(time.DateOnly), t.date(now)
			if n, ok := nicknames[c.Slug]; ok {
				data.Known += " (" + n + ")"
			}
			for n := range 30 {
				d := time.Date(now.Year(), now.Month(), now.Day()+n, 0, 0, 0, 0, c.Location())
				at := hours(prayer.Times(c, d.Year(), d.Month(), d.Day()))
				if n == 0 {
					for i, name := range t.Prayers {
						data.Today = append(data.Today, prayerDay{name, at[i : i+1]})
					}
				}
				data.Days = append(data.Days, prayerDay{t.shortDate(d), at})
			}
			var list []string
			for _, p := range data.Today {
				list = append(list, p.Label+" "+p.Times[0])
			}
			title, path := fmt.Sprintf(t.PrayerCityTitle, c.Name), "/prayer-times/"+c.Slug
			s.show(w, r, "prayer.html", t, path, view{Title: title + " | " + t.Site,
				Description: fmt.Sprintf(t.PrayerCityAbout, c.Name, data.Long, strings.Join(list, ", "), c.Zone()),
				Crumbs:      []link{{"/prayer-times", t.PrayerTimes}, {path, c.Name}},
				Subject: map[string]any{"@type": "WebPage", "name": title, "about": map[string]any{"@type": "City", "name": data.Known,
					"containedInPlace": map[string]any{"@type": "Country", "name": "Indonesia"},
					"geo":              map[string]any{"@type": "GeoCoordinates", "latitude": c.Lat, "longitude": c.Lng},
					"sameAs":           "https://www.wikidata.org/entity/" + c.Item}},
				Data: data})
			return
		}
		s.notFound(w, r)
	}
}

// nicknames are everyday names shown beside the official one. alsoCalled are other names and spellings people search for; a
// province or island leads to its largest city on the list.
var (
	nicknames  = map[string]string{"surakarta": "Solo", "yogyakarta": "Jogja"}
	alsoCalled = map[string]string{
		"aceh": "banda-aceh", "lampung": "bandar-lampung", "solo": "surakarta", "jogja": "yogyakarta", "yogya": "yogyakarta", "jogjakarta": "yogyakarta",
		"dki": "jakarta", "bali": "denpasar", "lombok": "mataram", "ujung pandang": "makassar", "riau": "pekanbaru",
	}
	notLetters   = regexp.MustCompile(`[^a-z]+`)
	scheduleWord = regexp.MustCompile(` (jadwal|jadual|imsak(iyah|iah)?|prayer times?|(salah|salat|namaz) times?) `)
	timeWord     = regexp.MustCompile(` (jam|waktu|times?) `)
	prayerWord   = regexp.MustCompile(` (s(h|y)?[ao]l+a[th]|sembahyang|prayers?|namaz|imsak(iyah|iah)?|ad?z[ah]+n|subuh|shubuh|fajr|dzuhur|dhuhur|zuhur|dhuhr|zuhr|ashar|asar|asr|maghrib|magrib|isya|isha) `)
)

// prayerSearch reads searches such as "jadwal sholat hari ini bandung" and gives the page that answers them, or "". sure is
// false when the words may as well be looked for in the translations, such as "waktu shalat".
func prayerSearch(q string) (path, city string, sure bool) {
	q = " " + strings.TrimSpace(notLetters.ReplaceAllString(strings.ToLower(q), " ")) + " "
	schedule := scheduleWord.MatchString(q)
	if !prayerWord.MatchString(q) {
		return "", "", false
	}
	best := "" // the longest name wins: Bandar Lampung, not Lampung
	try := func(name, slug string) {
		if len(name) > len(best) && strings.Contains(q, " "+name+" ") {
			best, city = name, slug
		}
	}
	for _, c := range prayer.Cities {
		name := strings.ToLower(c.Name)
		try(name, c.Slug)
		try(strings.ReplaceAll(name, " ", ""), c.Slug)
	}
	try("pangkal pinang", "pangkalpinang")
	try("tanjung pinang", "tanjungpinang")
	for name, slug := range alsoCalled {
		try(name, slug)
	}
	switch {
	case city != "":
		for _, c := range prayer.Cities {
			if c.Slug == city {
				return "/prayer-times/" + city, c.Name, true
			}
		}
	case schedule || timeWord.MatchString(q):
		return "/prayer-times", "", schedule
	}
	return "", "", false
}
