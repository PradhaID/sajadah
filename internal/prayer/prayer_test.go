package prayer

import (
	"encoding/json"
	"os"
	"testing"
	"time"
)

// The same sample of Kemenag's 2026 timetable as the app's test: within a minute of it, and mostly equal.
func TestKemenag(t *testing.T) {
	data, err := os.ReadFile("testdata/kemenag_2026.json")
	if err != nil {
		t.Fatal(err)
	}
	var sample struct {
		Cities []struct {
			Name     string
			Lat, Lng float64
			Offset   int
			Days     [][]string
		}
	}
	if err := json.Unmarshal(data, &sample); err != nil {
		t.Fatal(err)
	}
	same, all := 0, 0
	for _, c := range sample.Cities {
		for _, row := range c.Days {
			date, err := time.Parse(time.DateOnly, row[0])
			if err != nil {
				t.Fatal(err)
			}
			for i, got := range Times(City{Lat: c.Lat, Lng: c.Lng, Offset: c.Offset}, date.Year(), date.Month(), date.Day()) {
				want, err := time.ParseInLocation("2006-01-02 15:04", row[0]+" "+row[i+1], got.Location())
				if err != nil {
					t.Fatal(err)
				}
				if off := got.Sub(want).Abs(); off > time.Minute {
					t.Errorf("%s %s time %d: %s, Kemenag %s", c.Name, row[0], i, got.Format("15:04"), row[i+1])
				} else if off == 0 {
					same++
				}
				all++
			}
		}
	}
	if all != 5*15*7 || same*10 < all*9 {
		t.Errorf("%d of %d equal", same, all)
	}
	t.Logf("%d of %d equal", same, all)
}

// A slip in the list (a swapped sign, the wrong zone) moves a city off the map or its noon away from 12.
func TestCities(t *testing.T) {
	seen, island := map[string]bool{}, 0
	for _, c := range Cities {
		if seen[c.Slug] || c.Island < island || c.Lat < -11 || c.Lat > 6 || c.Lng < 95 || c.Lng > 141.1 {
			t.Errorf("%+v", c)
		}
		seen[c.Slug], island = true, c.Island
		for month := range 12 {
			d := Times(c, 2026, time.Month(month+1), 15)
			for i := 1; i < 7; i++ {
				if !d[i].After(d[i-1]) {
					t.Errorf("%s: times out of order: %v", c.Name, d)
				}
			}
			if noon := d[Dhuhr].Hour()*60 + d[Dhuhr].Minute(); noon < 11*60+10 || noon > 13*60 {
				t.Errorf("%s: noon at %d", c.Name, noon)
			}
		}
	}
}
