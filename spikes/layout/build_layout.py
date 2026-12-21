"""Work out where each line of the 604-page, 15-line Madinah mushaf starts in our Tanzil text.

Usage: python3 build_layout.py UTH_TXT MAKERS_TEXT_TS   -> lines.json (positions only, no Quran text)

A line is "S<surah>" (surah heading), "B<surah>" (basmala on its own line) or [surah, ayah, word]:
the first word on the line, counted from 0 in the Tanzil ayah without its basmala. A word number equal
to the number of words means the line starts with the ayah number. The build stops on any mismatch.
"""
import json, pathlib, re, sys, unicodedata

WORDS = re.compile(r"(?<= )(?![\u06D6-\u06DC])")
STAR, SAJDAH, END = "\u06DE", "\u06E9", "\u06DD"


def skeleton(word):
    """Bare letters, only to check that two spellings are the same word. Never shown or stored."""
    word = "".join(c for c in unicodedata.normalize("NFD", word) if "\u0621" <= c <= "\u064A" or c == "\u0671")
    return re.sub("[\u0621\u0640]", "", word).translate({0x671: 0x627, 0x649: 0x64A, 0x629: 0x647})


tanzil = {}
for line in pathlib.Path(sys.argv[1]).read_text(encoding="utf-8").splitlines():
    p = line.split("|")
    if len(p) == 3: tanzil[int(p[0]), int(p[1])] = [w.strip() for w in WORDS.split(p[2])]
basmala = [skeleton(w) for w in tanzil[1, 1]]
for (s, a), words in tanzil.items():
    if a == 1 and s not in (1, 9):
        assert [skeleton(w) for w in words[:4]] == basmala, s
        del words[:4]

src = pathlib.Path(sys.argv[2]).read_text(encoding="utf-8")
body = src[src.index("["):src.rindex("]") + 1]
body = re.sub(r"'([^'\n]*)'", lambda m: json.dumps(m[1]), body)
pages = json.loads(re.sub(r",(\s*\])", r"\1", body))  # parsed as data, never executed

out, todo = [], iter(tanzil.items())
key, words = next(todo); at, surah = 0, 0
for page in pages:
    lines = []
    for text in page:
        tokens = text.replace(SAJDAH, f" {SAJDAH} ").replace(STAR, f" {STAR} ").split()
        bare = [skeleton(t) for t in tokens]
        if END not in text and at == 0 and key[1] == 1 and surah < key[0]:
            surah += 1; lines.append(f"S{surah}"); continue
        if bare == basmala and at == 0 and key[1] == 1 and key[0] != 1:
            lines.append(f"B{surah}"); continue
        first = None
        for token in tokens:
            if token.startswith(END):
                number = int("".join(str(unicodedata.digit(c)) for c in token if c.isdigit()))
                while at < len(words) and words[at] in (SAJDAH, STAR): at += 1  # sign written only in Tanzil here
                assert number == key[1] and at == len(words), (key, token)
                first = first or [*key, at]
                key, words = next(todo, ((0, 0), [])); at = 0
                continue
            if token in (STAR, SAJDAH):
                if at < len(words) and words[at] == token: first = first or [*key, at]; at += 1
                continue
            while words[at] in (STAR, SAJDAH): first = first or [*key, at]; at += 1
            assert skeleton(words[at]) == skeleton(token), (key, at)
            first = first or [*key, at]; at += 1
        lines.append(first)
    out.append(lines)
assert key == (0, 0) and surah == 114 and len(out) == 604
assert [len(p) for p in out] == [8, 8] + [15] * 602

starts = [tuple(l) for p in out for l in p if isinstance(l, list)]
assert starts == sorted(set(starts))
assert sum(isinstance(l, str) and l[0] == "S" for p in out for l in p) == 114
assert sum(isinstance(l, str) and l[0] == "B" for p in out for l in p) == 112
pathlib.Path(__file__).with_name("lines.json").write_text(json.dumps(out, separators=(",", ":")).replace("]],[[", "]],\n[[") + "\n")
print(f"604 pages, {sum(map(len, out))} lines, {len(tanzil)} ayat, {sum(map(len, tanzil.values()))} words")
