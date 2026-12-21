"""Choose which letters to lengthen so that a line fills the page, using the Madina fonts' own wide forms.

Python port of the stretching rules for the Madinah mushafs in DigitalKhatt's just.service.ts
(github.com/DigitalKhatt/digitalkhatt-js, commit 17ea160, MIT licence, Copyright (c) 2020-present DigitalKhatt contributors). The order of the
steps, the letter pairs and the exceptions are theirs. The text is only read here, never changed.
"""
import re

RIGHT_ONLY = "آاٱأإدذرزوؤءة"
BASES = set(RIGHT_ONLY + "بتثجحخسشصضطظعغفقكلمنهيئى")
ASCENDANT = "آادذٱأإكلهة"
TEETH = "بتثنيئ"
R = "بتثنيئجحخسشصضطظعغفقمه"
BEH = re.compile("^.+([بتثنيسشصض][بتثنيم]).+$")
FINA = re.compile(f"^.*([{R}][{ASCENDANT}])$")
REH = re.compile(f".*([{R}][رز])")
OTHER = re.compile(f".*([{R}][لئبتثنيجحخطظعغفقةلم])")
KAF = re.compile("^.*([ك].).*$")
FINA2 = re.compile(f"([{R}][{ASCENDANT}])$")
REH2 = re.compile(f"([{R}][رز])")
OTHER2 = re.compile(f"([{R}][لئبتثنيجحخطظعغفقةلم])")
KASHIDAS = {"beh": [BEH], "fina": [FINA], "other": [REH, OTHER], "kaf": [KAF],
            "second, other part": [BEH, FINA, REH, OTHER], "second, same part": [BEH, FINA2, REH2, OTHER2]}
STEPS = [("beh", 2), ("بتثكن", 2), ("fina", 3), ("other", 2), ("ىصضسشفقيئ", 2), ("kaf", 1), ("beh", 1), ("بتثكن", 1),
         ("fina", 1), ("other", 1), ("ىصضسشفقيئ", 1), ("بتثكن", 2), ("ىصضسشفقيئبتثكن", 2), ("beh", 1), ("fina", 1),
         ("other", 1), ("ىصضسشفقيئبتثكن", 2), ("second, other part", 2), ("second, same part", 2)]
FULL, NOTHING, DONE, FORBIDDEN = range(4)


class Word:
    def __init__(self, text, start):
        self.text, self.start, self.parts, self.used = text, start, [("", [])], {}
        for i, ch in enumerate(text):
            if ch not in BASES: continue
            if ch == "ء": self.parts.append(("", []))
            letters, at = self.parts[-1]
            self.parts[-1] = (letters + ch, at + [start + i])
            if ch in RIGHT_ONLY and ch != "ء": self.parts.append(("", []))


class Stretch:
    """features: {position in the line: {feature: value}}."""
    def __init__(self, line, width, wanted, measure):
        self.line, self.width, self.wanted, self.measure = line, width, wanted, measure
        self.features, self.words, at = {}, [], 0
        for w in line.split(" "): self.words.append(Word(w, at)); at += len(w) + 1
        for w in self.words: w.width = measure(w.text, {})
        any(self.alternates(what, n) if what not in KASHIDAS else self.kashidas(what, n) for what, n in STEPS)

    def attempt(self, word, changes):
        new = {**self.features, **changes}
        width = self.measure(word.text, {i - word.start: f for i, f in new.items() if word.start <= i < word.start + len(word.text)})
        if width == word.width: return NOTHING
        if self.width + width - word.width >= self.wanted: return FULL
        self.width += width - word.width; word.width = width; self.features = new
        return DONE

    def fatha(self, at, value):
        """A fatha above a widened letter gets wider too."""
        for mark in ("\u064E", "\u0651\u064E"):
            if self.line.startswith(mark, at + 1): return {at + len(mark): {"cv01": 1 + value // 3}}
        return {}

    def kashida(self, word, letters, at, i):
        a, b, first, last = letters[i], letters[i + 1], i == 0, i + 1 == len(letters) - 1
        if "cv01" in self.features.get(at[i + 1], {}): return FORBIDDEN
        if b == "ق" and last: return FORBIDDEN
        if a == "ل" and (b in "كدذة" or b == "ه" and last): return FORBIDDEN
        if a in "ئبتثنيى" and not first and b in "رز": return FORBIDDEN
        f1 = dict(self.features.get(at[i], {})); f2 = {}
        f1["cv01"] = value = min(f1.get("cv01", 0) + 1, 6)
        if a in TEETH: f1["cv10"] = 1
        form = None
        if a == "ه" and b == "م" and last: form = "cv11"
        elif first and b in "جحخ" and (a in TEETH or a in "مفقل"): form = "cv12" if a in TEETH else {"م": "cv13", "ل": "cv15"}.get(a, "cv14")
        elif first and a in "عغ" and (b in "آادذٱأإل" or b in TEETH and letters[2:3] in ("س", "ش")): form = "cv16"
        elif a in "جحخ":
            if b in "آادذٱأإل" or b in "هة" and last or b in TEETH and i + 1 == len(letters) - 2 and letters[-1] in "رزن": form = "cv16"
            elif first and b == "م": form = "cv18"
        elif a in "سشصض" and b in "رز": form = "cv17"
        if form: f1[form] = f2[form] = 1
        f2["cv02"] = value if b in ASCENDANT and last else 2 * value
        return self.attempt(word, {at[i]: f1, at[i + 1]: f2})

    def kaf(self, word, at, i):
        second = {**self.features.get(at[i + 1], {}), "cv03": 1}
        return self.attempt(word, {at[i]: {**self.features.get(at[i], {}), "cv03": 1}, at[i + 1]: second, **self.fatha(at[i], second.get("cv01", 0))})

    def kashidas(self, kind, levels):
        found = [[(p, m.start(1)) for p in reversed(range(len(w.parts))) for e in KASHIDAS[kind] for m in e.finditer(w.parts[p][0])] for w in self.words]
        for _ in range(levels):
            for word, places in zip(self.words, found):
                if kind in ("beh", "fina", "other") and any(k in word.used for k in ("beh", "fina", "other") if k != kind): continue
                one = word.used.get("beh") or word.used.get("fina") or word.used.get("other")
                for p, i in places:
                    if kind == "second, other part" and one and one[0] == p: continue
                    if kind == "second, same part" and (p, i) in (one, word.used.get("second, other part")): continue
                    letters, at = word.parts[p]
                    result = self.kaf(word, at, i) if kind == "kaf" else self.kashida(word, letters, at, i)
                    if result == FULL: return True
                    if result == FORBIDDEN: continue
                    if result == DONE: word.used[kind] = (p, i)
                    break
        return False

    def alternates(self, letters, levels):
        for _ in range(levels):
            for word in self.words:
                for part, at in reversed(word.parts):
                    if not part or part[-1] not in letters or self.features.get(at[-1], {}).get("cv02"): continue
                    f = dict(self.features.get(at[-1], {})); f["cv01"] = min(f.get("cv01", 0) + 1, 12)
                    if self.attempt(word, {at[-1]: f, **self.fatha(at[-1], f["cv01"])}) == FULL: return True
                    break
        return False
