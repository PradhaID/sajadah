package quran

import "fmt"

// Characters that Tanzil 1.1 writes and 1.0.2 does not, or writes differently.
const (
	hamza       = 'ء'
	tatweel     = 'ـ'
	hamzaAbove  = '\u0654'
	alefMaqsura = 'ى'
	smallYeh    = '\u06E6'
	highYeh     = '\u06E7'
	star        = '\u06DE'
	sajdah      = '\u06E9'
)

// splitWords lists the only ayat where 1.1 writes as two words what 1.0.2 writes as one.
var splitWords = map[Key]bool{{2, 181}: true, {8, 6}: true, {13, 37}: true}

func isSign(r rune) bool { return r >= '\u06D6' && r <= '\u06DC' || r == star || r == sajdah }

// align finds where every character of an ayah in Tanzil 1.0.2 stands in the same ayah of Tanzil 1.1.
//
// It is not a general comparison. It accepts only the spelling differences listed here, and fails on anything else,
// so a mark can never be moved by a guess. respelled lists positions in old whose character is written differently.
// split allows one added space, for the words in splitWords.
func align(old, now []rune, split bool) (pos []int, respelled map[int]bool, err error) {
	pos, respelled = make([]int, len(old)), map[int]bool{}
	i, j := 0, 0
	at := func(s []rune, n int) rune {
		if n >= 0 && n < len(s) {
			return s[n]
		}
		return 0
	}
	for i < len(old) || j < len(now) {
		a, b := at(old, i), at(now, j)
		switch {
		case b == ' ' && isSign(at(now, j+1)): // a sign after a word, with its space
			j += 2
		case isSign(b) && at(now, j+1) == ' ': // a sign before a word, with its space
			j += 2
		case a != 0 && a == b:
			pos[i] = j
			i, j = i+1, j+1
		case a == hamza && b == tatweel && at(now, j+1) == hamzaAbove: // hamza on its own, now above a tatweel
			pos[i], respelled[i] = j+1, true
			i, j = i+1, j+2
		case a == smallYeh && b == tatweel && at(now, j+1) == highYeh: // small yeh, now above a tatweel
			pos[i], respelled[i] = j+1, true
			i, j = i+1, j+2
		case a == alefMaqsura && b == tatweel: // alef maqsura under a small alef, now a tatweel
			pos[i], respelled[i] = j, true
			i, j = i+1, j+1
		case split && b == ' ':
			split = false
			j++
		case b == tatweel: // a tatweel added under a small letter
			j++
		default:
			return nil, nil, fmt.Errorf("unknown spelling difference: U+%04X at %d, U+%04X at %d", a, i, b, j)
		}
	}
	return pos, respelled, nil
}
