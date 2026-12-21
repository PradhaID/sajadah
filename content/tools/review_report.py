"""Write the tajweed review pages for the ustadz, from the finished core pack.

Usage: python3 content/tools/review_report.py [BUILD_DIR] [OUT_DIR]   (needs fonttools, brotli, uharfbuzz, pillow)
Run from the project folder, after `go run ./cmd/build-content`.

Equal cases (same rule, same words, same letters marked) are shown once with their count. Words are drawn as
shapes with the bold font, as in the app, because colouring live text is not reliable. Nothing here judges tajweed.
"""
import collections, gzip, hashlib, html, json, pathlib, re, sys

root = pathlib.Path(__file__).resolve().parents[2]
build = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else root / "build/content")
out = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else root / "build/review"); out.mkdir(parents=True, exist_ok=True)
pack = json.loads((build / "manifest.json").read_text())["packs"][0]
raw = (build / pack["file"]).read_bytes(); assert hashlib.sha256(raw).hexdigest() == pack["sha256"], "damaged pack"
core = json.loads(gzip.decompress(raw)); findings = json.loads((build / "findings.json").read_text())

import mushaf, waqf
face = mushaf.Face("old")

NAMES = {"ghunnah": "Ghunnah", "hamzat_wasl": "Hamzah washal", "idghaam_ghunnah": "Idgham bighunnah", "idghaam_mutajanisayn": "Idgham mutajanisain",
         "idghaam_mutaqaribayn": "Idgham mutaqaribain", "idghaam_no_ghunnah": "Idgham bilaghunnah", "idghaam_shafawi": "Idgham syafawi (mimi)",
         "ikhfa": "Ikhfa", "ikhfa_shafawi": "Ikhfa syafawi", "iqlab": "Iqlab", "lam_shamsiyyah": "Lam syamsiyah", "madd_2": "Mad 2 harakat",
         "madd_246": "Mad 2, 4 atau 6 harakat", "madd_6": "Mad 6 harakat", "madd_munfasil": "Mad munfashil", "madd_muttasil": "Mad muttashil",
         "qalqalah": "Qalqalah", "silent": "Huruf yang tidak dibaca"}
assert sorted(NAMES) == sorted(core["rules"])
where = [(s["n"], a + 1) for s in core["surahs"] for a in range(s["ayat"])]
SIGNS = re.compile("[\u06D6-\u06DC]")


def case(i, start, end):
    """The words a mark touches, and which of their characters it covers."""
    text = core["ayat"][i]; starts = [0] + [m.start() for m in mushaf.WORDS.finditer(text)] + [len(text)]
    a, b = max(x for x in starts if x <= start), min(x for x in starts if x >= end)
    return text[a:b].rstrip(), start - a, end - a


used, shapes = set(), {}
def draw(text, start, end):
    key = text, start, end
    if key not in shapes:
        words, at = [], 0
        for w in mushaf.WORDS.split(text): words.append((w.rstrip(), {n: 1 for n in range(len(w)) if start <= at + n < end})); at += len(w)
        line, colour = face.text(words); advance, items = face.shape(line, colour)
        for g in items: face.outline(g[0])
        for sign in sorted((g for g in items if g[0] in face.signs), key=lambda g: g[2]): sign[2] += waqf.lift(sign, None, (0, items), None, face.outlines)
        assert any(g[3] for g in items), (text, start, end)  # every mark must be visible
        shapes[key] = advance, [g for g in items if face.outline(g[0])]
    advance, items = shapes[key]; used.update(g[0] for g in items)
    uses = "".join(f'<use href="#g{g}" x="{round(x)}" y="{-round(y)}"{' class="m"' if c else ""}/>' for g, x, y, c in items)
    return f'<svg viewBox="-150 -1750 {round(advance) + 300} 2750" style="height:5.5rem" role="img" aria-label="Kata dengan huruf yang ditandai">{uses}</svg>'


CSS = """:root{color-scheme:light}body{font:16px/1.5 system-ui,sans-serif;margin:0 auto;max-width:70rem;padding:1rem;color:#111;background:#fff}
a{color:#0b57d0}h1{font-size:1.5rem;margin:.5rem 0}.warn{border-left:4px solid #a34700;padding:.5rem 1rem;background:#fff6ee}
ol{list-style:none;padding:0;display:grid;grid-template-columns:repeat(auto-fill,minmax(17rem,1fr));gap:.75rem}
li{border:1px solid #ccc;border-radius:.5rem;padding:.75rem;content-visibility:auto;contain-intrinsic-size:auto 14rem}
li[data-v=benar]{border-color:#00703c;box-shadow:inset 0 0 0 1px #00703c}li[data-v=salah]{border-color:#b3261e;box-shadow:inset 0 0 0 1px #b3261e}
svg{display:block;max-width:100%;margin:auto}use{fill:#111}use.m{fill:#d0211c}
label{margin-right:1rem;display:inline-block;padding:.25rem 0}input[type=text]{width:100%;box-sizing:border-box;font:inherit;padding:.25rem}
table{border-collapse:collapse}td,th{border-bottom:1px solid #ddd;padding:.4rem .75rem;text-align:left}td.n{text-align:right;font-variant-numeric:tabular-nums}
.bar{position:sticky;top:0;background:#fff;border-bottom:1px solid #ccc;padding:.5rem 0;z-index:1}button{font:inherit;padding:.4rem .9rem}"""
JS = """const K='tajweed-'+VERSION+'-',ls=[...document.querySelectorAll('li')],out=document.getElementById('n');
const get=l=>{try{return JSON.parse(localStorage.getItem(K+l.id))||{}}catch{return {}}};
const count=()=>{let b=0,s=0;for(const l of ls){if(l.dataset.v=='benar')b++;if(l.dataset.v=='salah')s++}out.textContent=`${b} benar, ${s} salah, ${ls.length-b-s} belum diperiksa`};
for(const l of ls){const v=get(l);if(v.v){l.dataset.v=v.v;l.querySelector(`[value=${v.v}]`).checked=true}l.querySelector('[type=text]').value=v.t||''}count();
document.querySelector('ol').addEventListener('input',e=>{const l=e.target.closest('li'),r=l.querySelector(':checked');if(r)l.dataset.v=r.value;
localStorage.setItem(K+l.id,JSON.stringify({v:r?r.value:'',t:l.querySelector('[type=text]').value}));count()});
document.getElementById('save').onclick=()=>{const d=ls.map(l=>({id:l.id,aturan:l.dataset.r,tanda:l.dataset.m.split(' '),...get(l)})).filter(x=>x.v||x.t);
const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([JSON.stringify({versi:VERSION,hasil:d},null,1)],{type:'application/json'}));a.download='tinjauan-'+PAGE+'.json';a.click()};"""


def page(name, title, intro, cases):
    """cases: [(rule, grouping words, start, end, [(ayah index, start, end, words as in the source), ...])]"""
    used.clear(); items = []
    for rule, text, start, end, ayat in cases:
        refs = ["%d:%d" % where[i] for i in dict.fromkeys(m[0] for m in ayat)]; marks = " ".join("%d:%d:%d:%d" % (*where[i], s, e) for i, s, e, _ in ayat)
        assert all(core["ayat"][i][s - a:].startswith(t) for i, s, e, (t, a, b) in ayat)  # drawn text is the source text
        n = hashlib.sha256(f"{rule}|{text}|{start}|{end}|{name}".encode()).hexdigest()[:12]
        shown = ", ".join(refs[:4]) + (f" dan {len(refs) - 4} ayat lain" if len(refs) > 4 else "")
        label = NAMES.get(rule, "Tidak ada tanda di sumber")
        items.append(f'<li id="c{n}" data-r="{rule}" data-m="{marks}">{draw(*ayat[0][3])}<div><b>{label}</b> · {len(ayat)}× · {shown}</div>'
                     f'<div><label><input type=radio name=r{n} value=benar> Benar</label><label><input type=radio name=r{n} value=salah> Salah</label></div>'
                     f'<input type=text aria-label="Catatan untuk {refs[0]}" placeholder="Catatan"></li>')
    symbols = "".join(f'<path id="g{g}" transform="scale(1 -1)" d="{mushaf.svg_path(face.outline(g))}"/>' for g in sorted(used))
    # <use> moves the already flipped shape, so x and y are given in the flipped (downward) direction
    (out / f"{name}.html").write_text(f'<!doctype html><html lang=id><meta charset=utf-8><meta name=viewport content="width=device-width"><title>{html.escape(title)}</title><style>{CSS}</style>'
        f'<a href="index.html">← Daftar</a><h1>{html.escape(title)}</h1><p>{intro}</p><div class=bar><button id=save type=button>Unduh hasil</button> <span id=n role=status></span></div>'
        f'<svg width=0 height=0 style="position:absolute" aria-hidden=true><defs>{symbols}</defs></svg><ol>{"".join(items)}</ol>'
        f'<script>const VERSION="{pack["content_sha256"][:12]}",PAGE="{name}";{JS}</script></html>', encoding="utf-8")
    return name, title, sum(len(c[4]) for c in cases), len(cases)


def grouped(marks, keep_signs):
    groups = collections.defaultdict(list)
    for i, rule, start, end in marks:
        text, a, b = shown = case(i, start, end)
        if not keep_signs:  # only for grouping: a waqf sign outside the mark does not make a different case. Never drawn
            for m in reversed(list(re.finditer(" ?[\u06D6-\u06DC]", text))):
                if m.end() <= a: a -= len(m[0]); b -= len(m[0])
                elif m.start() < b: continue
                text = text[:m.start()] + text[m.end():]
        groups[rule, text, a, b].append((i, start, end, shown))
    return sorted(((*k, v) for k, v in groups.items()), key=lambda c: (c[0], -len(c[4]), c[4][0][0]))


crossing = {(f["i"], f["rule"], f["start"], f["end"]) for f in findings if f["kind"] == "crosses_sign"}
pick = lambda kind: [(f["i"], f.get("rule", ""), f["start"], f["end"]) for f in findings if f["kind"] == kind]
first = [
    page("1-tanda-waqaf", "1. Hukum yang melewati tanda waqaf", "Hukum ini berlaku antara dua kata, tetapi di antaranya ada tanda waqaf. Jika pembaca berhenti, hukumnya tidak berlaku. "
         "Apakah warnanya tetap ditampilkan? Tanda waqafnya ikut merah karena berada di antara huruf yang ditandai.", grouped(sorted(crossing), True)),
    page("2-ya-kecil", "2. Ya kecil dengan ejaan berbeda", "Teks sumber lama menulis ya kecil dengan karakter lain. Tandanya sudah dipindahkan ke huruf yang sama. Mohon diperiksa.", grouped(pick("respelled"), False)),
    page("3-ya-kecil-tanpa-tanda", "3. Ya kecil tanpa tanda di sumber", "Hurufnya sama seperti pada bagian 2, tetapi sumber tidak memberi hukum. Pilih “Benar” jika memang tidak perlu tanda. "
         "Jika perlu, pilih “Salah” dan tulis hukumnya.", grouped(pick("unmarked"), False)),
]
rules = collections.defaultdict(list)
for i, marks in enumerate(core["tajweed"]):
    for r, s, e in marks:
        if (i, core["rules"][r], s, e) not in crossing: rules[core["rules"][r]].append((i, core["rules"][r], s, e))
rest = [page(r.replace("_", "-"), NAMES[r], "Huruf merah adalah huruf yang ditandai. Kasus yang paling sering muncul ada di atas.", grouped(m, False)) for r, m in sorted(rules.items(), key=lambda x: len(x[1]))]
assert first[0][2] + sum(p[2] for p in rest) == sum(map(len, core["tajweed"]))  # every mark is in the report exactly once
def dots(n): return f"{n:,}".replace(",", ".")
def table(rows): return "<table><tr><th>Bagian<th>Tanda<th>Kasus berbeda</tr>" + "".join(f'<tr><td><a href="{n}.html">{html.escape(t)}</a><td class=n>{dots(m)}<td class=n>{dots(c)}</tr>' for n, t, m, c in rows) + "</table>"
(out / "index.html").write_text(f"""<!doctype html><html lang=id><meta charset=utf-8><meta name=viewport content="width=device-width"><title>Tinjauan tajwid</title><style>{CSS}</style>
<h1>Tinjauan tajwid</h1><p class=warn><b>Belum diperiksa oleh ustadz.</b> Data tajwid berasal dari proyek cpfair/quran-tajweed (CC BY 4.0). Teks Al-Qur'an: Tanzil Uthmani 1.1, tanzil.net, tidak diubah.</p>
<p>Setiap kartu menunjukkan satu kasus. Huruf yang ditandai berwarna merah. Pilih “Benar” atau “Salah”, dan tulis catatan bila perlu. Pilihan tersimpan di peramban ini. Setelah selesai dengan satu halaman, tekan “Unduh hasil” dan kirimkan berkasnya.</p>
<h2>Mulai dari sini</h2>{table(first)}<h2>Semua hukum</h2>{table(rest)}<p>Versi data: {pack["content_sha256"][:12]}</p></html>""", encoding="utf-8")
for p in first + rest: print(f"{p[0]:26}{p[2]:7} marks {p[3]:6} cases  {(out / (p[0] + '.html')).stat().st_size // 1024} KB")
print("cases in all", sum(p[3] for p in first + rest))
