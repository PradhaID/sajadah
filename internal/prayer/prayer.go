// Package prayer works out prayer times for Indonesian cities by the rule fitted to Kemenag's timetable. It is the same
// calculation as mobile/lib/prayer/times.dart and internal/web/src/prayer.ts (docs/decisions/0011-prayer-times.md).
package prayer

import (
	"math"
	"time"
)

// Names of the times, in the order of Day.
const (
	Imsak = iota
	Fajr
	Sunrise
	Dhuhr
	Asr
	Maghrib
	Isha
)

// City is a place to choose. Its position is from Wikidata (CC0), read 2026-12-23; Item is the entry's number there.
type City struct {
	Slug, Name string
	Lat, Lng   float64
	Offset     int // hours ahead of UTC: 7 WIB, 8 WITA, 9 WIT; Indonesia has no summer time
	Island     int // index in Islands
	Item       string
}

// Zone is the time zone's Indonesian abbreviation.
func (c City) Zone() string { return [3]string{"WIB", "WITA", "WIT"}[c.Offset-7] }

// Location is the city's clock.
func (c City) Location() *time.Location { return time.FixedZone(c.Zone(), c.Offset*3600) }

// Day holds one day's times.
type Day [7]time.Time

func sin(d float64) float64 { return math.Sin(d * math.Pi / 180) }
func cos(d float64) float64 { return math.Cos(d * math.Pi / 180) }

// sun gives the declination in degrees and the equation of time in hours (US Naval Observatory's approximate formula).
func sun(jd float64) (dec, eq float64) {
	n := jd - 2451545
	g, q := 357.529+0.98560028*n, 280.459+0.98564736*n
	l, e := q+1.915*sin(g)+0.020*sin(2*g), 23.439-0.00000036*n
	ra := math.Atan2(cos(e)*sin(l), cos(l)) * 180 / math.Pi / 15
	eq = math.Mod(q/15-ra+12, 24)
	if eq < 0 {
		eq += 24
	}
	return math.Asin(sin(e)*sin(l)) * 180 / math.Pi, eq - 12
}

// Times works out the times of a calendar day in a city. Every time exists this close to the equator.
func Times(c City, year int, month time.Month, day int) Day {
	midnight := time.Date(year, month, day, 0, 0, 0, 0, time.UTC) // hours below are from here, in UTC, and can be under 0
	jd := float64(midnight.Unix())/86400 + 2440587.5
	noonNear := func(h float64) float64 { _, eq := sun(jd + h/24); return 12 - c.Lng/15 - eq }
	noon := noonNear(noonNear(12))
	// When the sun is at an altitude before (-1) or after (1) noon. Repeated, as the sun moves on in the meantime.
	at := func(altitude, side float64) float64 {
		h := noon + side*6
		for range 4 {
			dec, _ := sun(jd + h/24)
			h = noonNear(h) + side*math.Acos((sin(altitude)-sin(dec)*sin(c.Lat))/(cos(dec)*cos(c.Lat)))*180/math.Pi/15
		}
		return h
	}
	dec, _ := sun(jd + noon/24)
	shadow := math.Atan(1/(1+math.Tan(math.Abs(c.Lat-dec)*math.Pi/180))) * 180 / math.Pi
	up := func(h float64, more int) time.Time {
		return midnight.Add(time.Duration(int(math.Ceil(h*60))+more) * time.Minute).In(c.Location())
	}
	d := Day{
		Fajr:    up(at(-20, -1), 2),
		Sunrise: midnight.Add(time.Duration(int(math.Floor(at(-1, -1)*60))-2) * time.Minute).In(c.Location()),
		Dhuhr:   up(noon, 3),
		Asr:     up(at(shadow, 1), 2),
		Maghrib: up(at(-1, 1), 2),
		Isha:    up(at(-18, 1), 2),
	}
	d[Imsak] = d[Fajr].Add(-10 * time.Minute)
	return d
}

// Islands groups the cities from west to east, in English and Indonesian.
var Islands = []map[string]string{
	{"en": "Sumatra", "id": "Sumatera"}, {"en": "Java", "id": "Jawa"}, {"en": "Kalimantan", "id": "Kalimantan"},
	{"en": "Bali and Nusa Tenggara", "id": "Bali dan Nusa Tenggara"}, {"en": "Sulawesi", "id": "Sulawesi"},
	{"en": "Maluku", "id": "Maluku"}, {"en": "Papua", "id": "Papua"},
}

// Cities are the large cities a reader can choose, by island.
var Cities = []City{
	{"banda-aceh", "Banda Aceh", 5.55, 95.3175, 7, 0, "Q5779"},
	{"medan", "Medan", 3.5894, 98.6739, 7, 0, "Q5972"},
	{"padang", "Padang", -0.9556, 100.3606, 7, 0, "Q7253"},
	{"pekanbaru", "Pekanbaru", 0.5333, 101.45, 7, 0, "Q7786"},
	{"batam", "Batam", 1.13, 104.0531, 7, 0, "Q10103"},
	{"tanjungpinang", "Tanjungpinang", 0.9188, 104.4554, 7, 0, "Q10104"},
	{"jambi", "Jambi", -1.6288, 103.6082, 7, 0, "Q7578"},
	{"bengkulu", "Bengkulu", -3.7956, 102.2592, 7, 0, "Q8042"},
	{"palembang", "Palembang", -2.9833, 104.7644, 7, 0, "Q8131"},
	{"pangkalpinang", "Pangkalpinang", -2.1, 106.1, 7, 0, "Q8179"},
	{"bandar-lampung", "Bandar Lampung", -5.4294, 105.2625, 7, 0, "Q8156"},
	{"serang", "Serang", -6.12, 106.1503, 7, 1, "Q10126"},
	{"tangerang", "Tangerang", -6.1703, 106.6403, 7, 1, "Q10127"},
	{"jakarta", "Jakarta", -6.1753, 106.8269, 7, 1, "Q3630"},
	{"depok", "Depok", -6.405, 106.8173, 7, 1, "Q10396"},
	{"bogor", "Bogor", -6.5978, 106.7993, 7, 1, "Q10393"},
	{"bekasi", "Bekasi", -6.2333, 107, 7, 1, "Q10392"},
	{"bandung", "Bandung", -6.9219, 107.6069, 7, 1, "Q10389"},
	{"semarang", "Semarang", -6.99, 110.4225, 7, 1, "Q11025"},
	{"yogyakarta", "Yogyakarta", -7.8005, 110.3913, 7, 1, "Q7568"},
	{"surakarta", "Surakarta", -7.5667, 110.8167, 7, 1, "Q4803"},
	{"malang", "Malang", -7.9689, 112.6327, 7, 1, "Q11445"},
	{"surabaya", "Surabaya", -7.2463, 112.7378, 7, 1, "Q11462"},
	{"pontianak", "Pontianak", -0.0206, 109.3414, 7, 2, "Q14168"},
	{"palangka-raya", "Palangka Raya", -2.21, 113.92, 7, 2, "Q14409"},
	{"banjarmasin", "Banjarmasin", -3.3144, 114.5923, 8, 2, "Q14182"},
	{"balikpapan", "Balikpapan", -1.2379, 116.8563, 8, 2, "Q14492"},
	{"samarinda", "Samarinda", -0.5022, 117.1536, 8, 2, "Q14499"},
	{"tarakan", "Tarakan", 3.3, 117.6333, 8, 2, "Q14501"},
	{"denpasar", "Denpasar", -8.6717, 115.2339, 8, 3, "Q11506"},
	{"mataram", "Mataram", -8.5833, 116.1167, 8, 3, "Q14126"},
	{"kupang", "Kupang", -10.1633, 123.5778, 8, 3, "Q14155"},
	{"mamuju", "Mamuju", -2.6786, 118.8933, 8, 4, "Q1070920"},
	{"makassar", "Makassar", -5.1331, 119.4136, 8, 4, "Q14634"},
	{"palu", "Palu", -0.895, 119.8594, 8, 4, "Q15826"},
	{"kendari", "Kendari", -3.9675, 122.5947, 8, 4, "Q15379"},
	{"gorontalo", "Gorontalo", 0.5422, 123.0614, 8, 4, "Q14525"},
	{"manado", "Manado", 1.4931, 124.8413, 8, 4, "Q15847"},
	{"ternate", "Ternate", 0.7833, 127.3667, 9, 5, "Q19151"},
	{"ambon", "Ambon", -3.6967, 128.1783, 9, 5, "Q18970"},
	{"sorong", "Sorong", -0.8796, 131.261, 9, 6, "Q26837"},
	{"manokwari", "Manokwari", -0.8667, 134.0833, 9, 6, "Q848672"},
	{"nabire", "Nabire", -3.3632, 135.5042, 9, 6, "Q24854639"},
	{"jayapura", "Jayapura", -2.5425, 140.7045, 9, 6, "Q27860"},
	{"merauke", "Merauke", -8.4667, 140.3333, 9, 6, "Q388245"},
}
