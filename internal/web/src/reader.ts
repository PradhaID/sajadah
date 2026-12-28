// Adds to pages that already work without it: swiping, tapping a word, notes, text size and last read.
// Browser storage keys and formats are those of the old site, so nobody loses anything.

const byId = <T extends HTMLElement>(id: string) => document.getElementById(id) as T | null;

function read<T>(key: string, check: (v: unknown) => v is T): T | null {
  try {
    const v: unknown = JSON.parse(localStorage.getItem(key) ?? "null");
    return check(v) ? v : null;
  } catch {
    return null;
  }
}
function store(key: string, value: string) {
  try {
    localStorage.setItem(key, value);
  } catch {
    /* storage is full or switched off: reading still works */
  }
}

type LastRead = { surah: number; surahName: string; ayah: number; page: number };
const isRecord = (v: unknown): v is Record<string, unknown> => typeof v === "object" && v !== null && !Array.isArray(v);
const isLastRead = (v: unknown): v is LastRead => isRecord(v) && Number.isInteger(v.surah) && Number.isInteger(v.ayah);
const ayahKey = /^\d{1,3}:\d{1,3}$/;

const usualScale = 1.21; // what the old site stored for normal size
function setSize(step: number) {
  let scale = Number.parseFloat(localStorage.getItem("quran_font_scale") ?? "") || usualScale;
  if (step) {
    scale = Math.min(2.4, Math.max(0.8, scale + step * 0.12));
    store("quran_font_scale", scale.toFixed(2));
  }
  document.documentElement.style.setProperty("--scale", (Math.min(2.4, Math.max(0.8, scale)) / usualScale).toFixed(3));
}

function dialogs() {
  // Browsers without the command attribute.
  if (!("commandForElement" in HTMLButtonElement.prototype)) {
    for (const b of document.querySelectorAll<HTMLButtonElement>("button[commandfor]")) {
      b.addEventListener("click", () => byId<HTMLDialogElement>(b.getAttribute("commandfor")!)?.showModal());
    }
  }
  const settings = byId<HTMLDialogElement>("settings");
  settings?.addEventListener("submit", () => {
    const back = settings.querySelector<HTMLInputElement>("input[name=back]");
    if (back) back.value = location.pathname + location.search; // the reader may have turned pages since
  });
  for (const b of document.querySelectorAll<HTMLButtonElement>("[data-size]")) b.addEventListener("click", () => setSize(Number(b.dataset.size)));
}

function home(main: HTMLElement) {
  const prefix = main.dataset.prefix ?? "";
  const last = read("lastReadPosition", isLastRead), place = byId("continue");
  if (last && place) {
    const link = place.querySelector("a")!;
    link.href = `${prefix}/${last.surah}:${last.ayah}#mushaf`; // on with the page, past the ayah shown above it
    link.querySelector("span")!.textContent = `${last.surahName ?? ""} ${last.surah}:${last.ayah}`;
    place.hidden = false;
  }
  const notes = Object.entries(read("quran_notes", isRecord) ?? {}).filter(([k, v]) => ayahKey.test(k) && typeof v === "string" && v);
  const list = byId("notes");
  if (!list) return;
  if (!notes.length) {
    const empty = list.querySelector<HTMLElement>(".no-notes");
    if (empty) empty.hidden = false;
    return;
  }
  const order = (k: string) => k.split(":").reduce((a, n) => a * 1000 + Number(n), 0);
  for (const [key, text] of notes.sort((a, b) => order(a[0]) - order(b[0]))) {
    const item = document.createElement("li"), link = document.createElement("a"), p = document.createElement("p");
    link.href = `${prefix}/${key}`;
    link.textContent = key;
    p.textContent = text as string;
    item.append(link, p);
    list.querySelector("ul")!.append(item);
  }
  list.hidden = false;
}

// A drawer slides in from the left over the page; it is a modal dialog whose open and closed states are two scroll-snap
// stops, so a swipe closes it natively. `before` runs each time it opens.
function slideDrawer(drawer: HTMLDialogElement, openers: HTMLElement[], close: HTMLElement, before = () => {}) {
  const scroller = drawer.querySelector<HTMLElement>(".drawer-scroller")!, sheet = drawer.querySelector<HTMLElement>(".drawer-sheet")!;
  const expanded = (v: string) => openers.forEach((o) => o.setAttribute("aria-expanded", v));
  async function show() {
    before();
    drawer.showModal();
    if (!CSS.supports("scroll-initial-target", "nearest")) {
      scroller.scrollTo({ left: scroller.offsetWidth, behavior: "instant" });
      await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
    }
    scroller.scrollTo({ left: 0, behavior: "auto" });
  }
  const hide = () => scroller.scrollTo({ left: scroller.offsetWidth, behavior: "auto" });
  const seen = 1 / innerWidth;
  new IntersectionObserver(
    (entries) => {
      const r = entries.at(-1)!.intersectionRatio;
      if (r < seen && drawer.open) {
        drawer.close();
        expanded("false");
      }
      if (r === 1) expanded("true");
    },
    { root: drawer, threshold: [seen, 1] },
  ).observe(sheet);
  openers.forEach((o) =>
    o.addEventListener("click", (e) => {
      e.preventDefault();
      show();
    }),
  );
  close.addEventListener("click", hide);
  drawer.addEventListener("click", (e) => !sheet.contains(e.target as Node) && hide());
  drawer.addEventListener("cancel", (e) => {
    if (e.cancelable) {
      e.preventDefault();
      hide();
    }
  });
  if (!CSS.supports("animation-timeline: scroll()")) {
    scroller.addEventListener("scroll", () => drawer.style.setProperty("--drawer-backdrop", String(1 - scroller.scrollLeft / sheet.offsetWidth)));
  }
}

// The notes drawer lists every note; notes are read fresh each time it opens.
function notesDrawer(prefix: string) {
  const drawer = byId<HTMLDialogElement>("notes-drawer");
  const openers = [...document.querySelectorAll<HTMLElement>("#notes-open, [data-notes]")];
  if (!drawer || !openers.length) return;
  const list = byId("notes-list")!, empty = byId("notes-empty")!;
  const order = (k: string) => k.split(":").reduce((a, n) => a * 1000 + Number(n), 0);
  slideDrawer(drawer, openers, byId("notes-close")!, () => {
    const notes = Object.entries(read("quran_notes", isRecord) ?? {})
      .filter((e): e is [string, string] => ayahKey.test(e[0]) && typeof e[1] === "string" && e[1] !== "")
      .sort((a, b) => order(a[0]) - order(b[0]));
    list.replaceChildren(
      ...notes.map(([key, text]) => {
        const item = document.createElement("li"), link = document.createElement("a"), b = document.createElement("b"), p = document.createElement("span");
        link.href = `${prefix}/${key}`;
        b.textContent = key;
        p.textContent = text;
        link.append(b, p);
        item.append(link);
        return item;
      }),
    );
    empty.hidden = notes.length > 0;
  });
}

// The menu drawer holds the main pages on narrow screens, where the sidebar is hidden.
function menuDrawer() {
  const drawer = byId<HTMLDialogElement>("menu-drawer");
  const openers = [...document.querySelectorAll<HTMLElement>("[data-menu]")];
  if (drawer && openers.length) slideDrawer(drawer, openers, byId("menu-close")!);
}

function reader(book: HTMLElement) {
  const data = book.dataset, last = Number(data.last);
  const track = book.querySelector<HTMLElement>(".track")!;
  const own = track.querySelector<HTMLElement>(".slide")!;
  let current = Number(data.page), moving = 0, seen = 0, ahead = 1, width = track.clientWidth;
  // On a wide landscape screen two facing pages show at once, as in a printed mushaf: 1 and 2, 3 and 4, and so on.
  const two = matchMedia("(min-width: 64rem) and (orientation: landscape)");
  const first = (n: number) => (two.matches ? n - ((n + 1) % 2) : n);
  const shown = (n: number) => (two.matches && first(n) < last ? [first(n), first(n) + 1] : [first(n)]);
  const isOpen = (n: number) => shown(current).includes(n);
  const pageWidth = () => track.clientWidth / (two.matches ? 2 : 1);
  const slides: HTMLElement[] = [];
  const loading = new Map<number, AbortController>();

  // Closed pages are out of reach of the keyboard and screen readers. The drawing itself is never made inert: it has
  // nothing to focus, and restyling its thousands of letters would hold up the end of a turn.
  function active(slide: HTMLElement, on: boolean) {
    slide.tabIndex = on ? 0 : -1;
    if (on) slide.removeAttribute("aria-hidden");
    else slide.setAttribute("aria-hidden", "true");
    for (const part of slide.querySelectorAll<HTMLElement>(":scope > p, .own-ayah, .where, .ayat, .source")) part.inert = !on;
  }

  // One empty place for every page, so the scroll position alone says which page is open.
  const before = document.createDocumentFragment(), after = document.createDocumentFragment();
  for (let n = 1; n <= last; n++) {
    let slide = own;
    if (n !== current) {
      slide = document.createElement("article");
      slide.className = "slide";
      slide.dir = "ltr";
      slide.dataset.n = String(n);
      (n < current ? before : after).append(slide);
    }
    slide.setAttribute("aria-label", `${data.label} ${n} ${data.of} ${last}`);
    active(slide, isOpen(n));
    slides.push(slide);
  }
  track.prepend(before);
  track.append(after);
  const left = (n: number) => -(first(n) - 1) * pageWidth(); // right to left: later pages have negative positions
  const jump = (n: number) => track.scrollTo({ left: left(n), behavior: "instant" });
  jump(current);

  const say = (n: number, text: string, again = false) => {
    const p = document.createElement("p");
    p.textContent = text;
    if (again) {
      const b = document.createElement("button");
      b.className = "button";
      b.textContent = data.retry ?? "";
      b.addEventListener("click", () => void load(n));
      p.append(document.createElement("br"), b);
    }
    slides[n - 1]!.replaceChildren(p);
    active(slides[n - 1]!, isOpen(n));
  };

  // A page is a lot to take in, so a neighbour waits while the script turns a page. The browser moves a swiped page by
  // itself, so a swipe needs no wait, and fast swipes must not run ahead into empty pages.
  async function idle() {
    while (moving) await new Promise((done) => setTimeout(done, 50));
  }

  async function load(n: number) {
    const slide = slides[n - 1];
    if (!slide || slide.querySelector(".leaf") || loading.has(n)) return;
    const stop = new AbortController();
    loading.set(n, stop);
    say(n, data.loading ?? "");
    try {
      const answer = await fetch(`${data.fragment}${n}`, { signal: stop.signal });
      if (!answer.ok) throw new Error(String(answer.status));
      const page = document.createElement("template");
      page.innerHTML = await answer.text(); // our own server's page
      if (n !== current) await idle();
      if (stop.signal.aborted) throw new Error("no longer near");
      slide.replaceChildren(page.content);
      active(slide, isOpen(n));
      if (n === current) opened();
    } catch {
      if (stop.signal.aborted) slide.replaceChildren();
      else say(n, data.failed ?? "", true);
    } finally {
      loading.delete(n);
    }
  }

  /** Loads the pages near n, more of them in the reading direction, and lets go of distant ones. */
  function around(near = current) {
    for (const [n, stop] of loading) if (Math.abs(n - near) > 5) stop.abort();
    for (const slide of slides) if (slide.firstChild && Math.abs(Number(slide.dataset.n) - near) > 6) slide.replaceChildren();
    void load(near).then(() => {
      for (const d of [1, 2, 3, 4, -1, -2]) void load(near + d * ahead);
    });
  }

  function choose(keys: string | string[]) {
    const list = typeof keys === "string" ? [keys] : keys;
    for (const e of track.querySelectorAll(".chosen")) e.classList.remove("chosen");
    for (const e of track.querySelectorAll("rect.mark")) e.remove();
    // Both open pages: on a spread the ayah may be on either, or run across both.
    const open = shown(current).map((n) => slides[n - 1]!);
    for (const slide of open) for (const key of list) slide.querySelector(`[data-ayah="${key}"]`)?.classList.add("chosen");
    // One background per printed line, behind the letters.
    for (const line of open.flatMap((slide) => [...slide.querySelectorAll<SVGGElement>(".mushaf > g")])) {
      const boxes = [...line.querySelectorAll<SVGGElement>("g[data-a]")].filter((g) => list.includes(g.getAttribute("data-a")!)).map((g) => g.getBBox());
      if (!boxes.length) continue;
      const mark = document.createElementNS("http://www.w3.org/2000/svg", "rect"), pad = 60;
      const x = Math.min(...boxes.map((b) => b.x)) - pad, y = Math.min(...boxes.map((b) => b.y)) - pad / 2;
      const values = { x, y, width: Math.max(...boxes.map((b) => b.x + b.width)) + pad - x, height: Math.max(...boxes.map((b) => b.y + b.height)) + pad / 2 - y, rx: 90 };
      mark.setAttribute("class", "mark");
      for (const [name, value] of Object.entries(values)) mark.setAttribute(name, String(Math.round(value)));
      line.prepend(mark);
    }
  }

  /** Remembers the open page. key: a particular ayah, or the first on the page. */
  function opened(key?: string) {
    const link = slides[current - 1]!.querySelector<HTMLAnchorElement>(".where a");
    if (!link) return;
    const ref = key ?? link.pathname.split("/").pop()!;
    const [surah, ayah] = ref.split(":").map(Number) as [number, number];
    const name = link.textContent ?? "";
    if (!key) {
      history.replaceState(null, "", link.pathname);
      document.title = `${name} — ${ref} | ${data.site}`;
      document.querySelector("#heading")!.textContent = `${name} ${ref}`;
    }
    // The language link opens the same page and ayah in the other language.
    const prefix = data.prefix ?? "";
    for (const other of document.querySelectorAll<HTMLAnchorElement>("a[hreflang]")) other.pathname = `${prefix ? "" : "/id"}/${ref}`;
    store("lastReadPosition", JSON.stringify({ surah, surahName: name, ayah, page: current } satisfies LastRead));
  }

  const next = byId<HTMLAnchorElement>("next")!, previous = byId<HTMLAnchorElement>("previous")!, place = byId("place")!;
  function settle() {
    if (moving || !track.clientWidth || track.clientWidth !== width) return; // the resize observer puts the page back first
    const n = first(Math.min(last, Math.max(1, Math.round(-track.scrollLeft / pageWidth()) + 1)));
    if (n === first(current)) return;
    const focused = slides[current - 1]!.contains(document.activeElement);
    for (const m of shown(current)) active(slides[m - 1]!, false);
    current = n;
    const slide = slides[n - 1]!;
    for (const m of shown(n)) {
      active(slides[m - 1]!, true);
      slides[m - 1]!.scrollTop = 0;
    }
    if (focused) slide.focus({ preventScroll: true });
    place.textContent = `${data.label} ${shown(n).join("–")} ${data.of} ${last}`;
    for (const [a, off] of [[next, shown(n).includes(last)], [previous, n === 1]] as const) {
      if (off) a.setAttribute("aria-disabled", "true");
      else a.removeAttribute("aria-disabled");
    }
    clearTimeout(later);
    later = window.setTimeout(() => {
      opened();
      copySource();
      around();
    }, 60); // after the turned page is on screen
  }
  let later = 0;
  const label = () => (place.textContent = `${data.label} ${shown(current).join("–")} ${data.of} ${last}`);
  label();
  two.addEventListener("change", label);

  const calm = matchMedia("(prefers-reduced-motion: reduce)");
  const turnTime = 120; // the whole turn, with drawing, must stay under 200 ms
  function turn(step: number) {
    const to = first(current) + step * (two.matches ? 2 : 1);
    if (moving || to < 1 || to > last) return;
    const start = track.scrollLeft, end = left(to), t0 = performance.now();
    const finish = () => {
      moving = 0;
      track.style.scrollSnapType = "";
      jump(to);
      settle();
    };
    if (calm.matches) return finish();
    track.style.scrollSnapType = "none"; // or the browser pulls every step back to a page
    const move = (now: number) => {
      const part = Math.min(1, Math.max(0, (now - t0) / turnTime));
      track.scrollLeft = start + (end - start) * (1 - (1 - part) ** 3);
      if (part < 1) moving = requestAnimationFrame(move);
      else finish();
    };
    moving = requestAnimationFrame(move);
  }
  for (const [a, step] of [[next, 1], [previous, -1]] as const) {
    a.addEventListener("click", (e) => {
      if (e.ctrlKey || e.metaKey || e.shiftKey) return;
      e.preventDefault();
      turn(step);
    });
    a.setAttribute("role", "button");
    a.tabIndex = 0;
    a.addEventListener("keydown", (e) => {
      if (e.key === " " || (e.key === "Enter" && !a.href)) {
        e.preventDefault();
        turn(step);
      }
    });
  }
  document.addEventListener("keydown", (e) => {
    if (e.ctrlKey || e.metaKey || e.altKey || e.shiftKey || document.querySelector("dialog[open]")) return;
    if (e.target instanceof Element && e.target.closest("input,textarea,select")) return;
    if (e.key === "ArrowDown" || e.key === "ArrowUp") {
      e.preventDefault();
      return stepAyah(e.key === "ArrowDown" ? 1 : -1);
    }
    if (e.key !== "ArrowLeft" && e.key !== "ArrowRight") return;
    e.preventDefault();
    turn(e.key === "ArrowLeft" ? 1 : -1);
  });
  let quiet = 0;
  track.addEventListener("scroll", () => {
    const n = Math.round(-track.scrollLeft / pageWidth()) + 1;
    if (n !== seen) {
      if (seen) ahead = n > seen ? 1 : -1;
      seen = n;
      if (!moving) around(n);
    }
    clearTimeout(quiet);
    quiet = window.setTimeout(settle, "onscrollend" in window ? 400 : 120);
  }, { passive: true });
  track.addEventListener("scrollend", settle);
  new ResizeObserver(() => {
    if (track.clientWidth === width) return;
    width = track.clientWidth;
    for (const m of [current - 1, current, current + 1]) if (slides[m - 1]) active(slides[m - 1]!, isOpen(m));
    jump(current);
    requestAnimationFrame(() => jump(current)); // again once the new layout and snapping have settled
    label();
  }).observe(track);

  // Tapping near a word shows its rules and the note of its ayah.
  const sheet = byId<HTMLDialogElement>("word")!, note = byId<HTMLTextAreaElement>("note")!;
  let open = "", picked: string[] = [];
  // Every ayah on the open pages, in reading order, for choosing a run of them.
  const order = () => [...new Set(shown(current).flatMap((n) => [...slides[n - 1]!.querySelectorAll(".ayat section[data-ayah]")].map((s) => s.getAttribute("data-ayah")!)))];
  function pick(key: string, extend: boolean) {
    const all = order(), from = all.indexOf(picked[0] ?? ""), to = all.indexOf(key);
    picked = extend && from >= 0 && to >= 0 ? all.slice(Math.min(from, to), Math.max(from, to) + 1) : [key];
    const p = byId("picked")!, tools = document.querySelector<HTMLElement>(".ayah-tools")!;
    p.hidden = picked.length < 2;
    p.textContent = `${picked[0]}–${picked.at(-1)!.split(":")[1]}: ${picked.length} ${tools.dataset.pickedText}`;
    const last = all.indexOf(picked.at(-1)!);
    byId<HTMLButtonElement>("next-ayah")!.hidden = last < 0 || last === all.length - 1;
  }
  // The glyphs of an ayah on the open pages, for placing the callout and for keyboard moves.
  const glyphsOf = (key: string) => shown(current).flatMap((n) => [...slides[n - 1]!.querySelectorAll(`g[data-a="${key}"]`)]);
  // Down and Up move to the next or previous ayah, turning the page past the first or last one on it.
  function stepAyah(dir: 1 | -1) {
    const all = order();
    const at = open ? all.indexOf(open) : -1;
    const to = at < 0 ? (dir > 0 ? all[0] : all.at(-1)) : all[at + dir];
    if (to) return show(to, glyphsOf(to)[0] ?? null);
    const before = all.join();
    turn(dir);
    const t0 = performance.now();
    const wait = () => {
      const now = order();
      if (now.length && now.join() !== before) {
        const k = dir > 0 ? now[0]! : now.at(-1)!;
        return show(k, glyphsOf(k)[0] ?? null);
      }
      if (performance.now() - t0 < 1500) requestAnimationFrame(wait);
    };
    requestAnimationFrame(wait);
  }
  function show(key: string, word: Element | null, extend = false, quiet = false) {
    open = key;
    pick(key, extend);
    choose(picked);
    opened(open);
    byId("word-title")!.textContent = open;
    // Where this ayah is in its surah, so the reader can tell how much is left.
    const [su, ay] = open.split(":").map(Number) as [number, number], total = Number(data.counts?.split(",")[su - 1]);
    const progress = byId("word-progress")!;
    if (total) {
      const share = Math.round((ay / total) * 100);
      progress.querySelector(".progress-text")!.textContent = `${progress.dataset.of!.replace("%d", String(ay)).replace("%d", String(total))} · ${share}%`;
      progress.querySelector<HTMLElement>(".progress-bar > span")!.style.width = `${(ay / total) * 100}%`;
    }
    const rules = [...new Set([...(word?.querySelectorAll("use[class]") ?? [])].map((p) => p.getAttribute("class")!))];
    byId("word-rules")!.replaceChildren(...rules.map((c) => {
      const li = document.createElement("li");
      const name = document.querySelector<HTMLAnchorElement>(`#settings .legend li.${c} a`);
      li.className = c;
      if (name) li.append(name.cloneNode(true));
      return li;
    }));
    byId("word-none")!.hidden = rules.length > 0;
    byId("word-tajweed")!.hidden = !word; // opened from an ayah's note button, not a word
    // The translation already on the page, shown whole; nothing when translations are off.
    const section = (word ?? track).closest(".slide")?.querySelector(`.ayat section[data-ayah="${open}"]`) ?? track.querySelector(`.ayat section[data-ayah="${open}"]`);
    byId("word-text")!.replaceChildren(...[...(section?.querySelectorAll<HTMLElement>(":scope > p[lang]:not([lang=ar]), :scope > details") ?? [])].map((p) => p.cloneNode(true)));
    // The translation's publisher, version and source go with it wherever it is shown.
    const credits = [...(section?.closest(".leaf")?.querySelectorAll(".tr-credit") ?? [])];
    if (section?.querySelector(":scope > p[lang]:not([lang=ar])") && credits.length) {
      const p = document.createElement("p");
      p.className = "credit";
      p.append(...credits.flatMap((c, i) => (i ? [" · ", c.cloneNode(true)] : [c.cloneNode(true)])));
      byId("word-text")!.append(p);
    }
    byId("word-translation")!.hidden = !byId("word-text")!.hasChildNodes();
    const saved = (read("quran_notes", isRecord) ?? {})[open];
    note.value = typeof saved === "string" ? saved : "";
    hide();
    if (sideOn()) {
      body.hidden = false;
      byId("side-empty")!.hidden = true;
      if (!word && !quiet) note.focus();
      return;
    }
    // Beside the word on wide screens; a sheet from the bottom on phones, and for the note button.
    if (word && wide.matches) {
      sheet.setAttribute("popover", "auto");
      sheet.showPopover();
      const r = word.getBoundingClientRect(), w = sheet.offsetWidth, h = sheet.offsetHeight;
      // Keep the whole ayah readable: below its last line, else above its first line, else beside the word as before.
      const boxes = glyphsOf(open).map((g) => g.getBoundingClientRect()).filter((b) => b.height > 0);
      const top = Math.min(r.top, ...boxes.map((b) => b.top)), bottom = Math.max(r.bottom, ...boxes.map((b) => b.bottom));
      const left = Math.min(Math.max(8, r.left + r.width / 2 - w / 2), innerWidth - w - 8);
      const fitsBelow = bottom + 12 + h < innerHeight, fitsAbove = top - h - 12 >= 8;
      const below = fitsBelow || (!fitsAbove && r.bottom + 12 + h < innerHeight);
      sheet.style.left = `${left}px`;
      sheet.style.top = `${fitsBelow ? bottom + 12 : fitsAbove ? top - h - 12 : below ? r.bottom + 12 : Math.max(8, r.top - h - 12)}px`;
      sheet.style.setProperty("--arrow-x", `${Math.min(Math.max(20, r.left + r.width / 2 - left), w - 20)}px`);
      sheet.classList.toggle("below", below);
      sheet.classList.toggle("above", !below);
    } else {
      sheet.removeAttribute("popover");
      sheet.style.left = sheet.style.top = "";
      sheet.showModal();
      if (!word) note.focus();
    }
  }
  const wide = matchMedia("(min-width: 48rem)");
  // On wide screens the word details can live in a side panel instead of a callout. Hidden or shown is remembered.
  const side = byId("side")!, sideWord = byId("side-word")!, toggle = byId("side-toggle")!, body = sheet.querySelector<HTMLElement>(".word-body")!;
  const sideOn = () => two.matches && localStorage.getItem("sajadah_side") !== "hidden";
  function placeSide() {
    const on = sideOn();
    side.hidden = !two.matches;
    side.inert = !on;
    document.body.classList.toggle("with-side", on);
    toggle.setAttribute("aria-expanded", String(on));
    if (on && body.parentElement !== sideWord) {
      hide();
      sideWord.append(body);
      body.hidden = !open;
    } else if (!on && body.parentElement !== sheet) {
      sheet.prepend(body);
      body.hidden = false;
    }
    byId("side-empty")!.hidden = !!open;
    copySource();
  }
  // With the panel shown, the page's notice and credits move into it, so the pages stay clean.
  function copySource() {
    const from = document.querySelector(`.slide[data-n="${current}"] footer.source, .slide:not([aria-hidden]) footer.source`);
    if (from) byId("side-source")!.replaceChildren(...[...from.children].map((c) => c.cloneNode(true)));
  }
  document.addEventListener("click", (e) => {
    const b = e.target instanceof Element && e.target.closest("#side-toggle, #side-close");
    if (!b) return;
    store("sajadah_side", b.id === "side-close" || sideOn() ? "hidden" : "shown");
    placeSide();
    if (b.id === "side-close") toggle.focus();
  });
  two.addEventListener("change", placeSide);
  placeSide();
  // Close buttons are form method="dialog", which only closes a modal; a callout is a popover, so close it here.
  sheet.addEventListener("submit", (e) => {
    if (!sheet.matches(":popover-open")) return;
    e.preventDefault();
    sheet.hidePopover();
  });
  function hide() {
    if (sheet.matches(":popover-open")) sheet.hidePopover();
    else if (sheet.open) sheet.close();
  }
  // A callout belongs to one spot on one page: it goes when the page moves.
  track.addEventListener("scroll", () => sheet.matches(":popover-open") && sheet.hidePopover(), { passive: true, capture: true });
  addEventListener("resize", () => sheet.matches(":popover-open") && sheet.hidePopover());
  track.addEventListener("click", (e) => {
    const button = (e.target as Element).closest<HTMLElement>("[data-note]");
    if (button) return show(button.dataset.note!, null);
    const svg = (e.target as Element).closest(".mushaf");
    if (!svg) return;
    let best: Element | null = null, distance = 24;
    for (const g of svg.querySelectorAll("g[data-a]")) {
      const r = g.getBoundingClientRect();
      const d = Math.hypot(Math.max(r.left - e.clientX, 0, e.clientX - r.right), Math.max(r.top - e.clientY, 0, e.clientY - r.bottom));
      if (d < distance) [best, distance] = [g, d];
    }
    if (!best) return;
    show(best.getAttribute("data-a")!, best, e.shiftKey && !!open);
  });

  // Copy: the ayahs exactly as in the source text, then where they are and where the text comes from.
  const tools = document.querySelector<HTMLElement>(".ayah-tools")!, tip = tools.querySelector<HTMLElement>(".tip")!;
  let tipTimer = 0, lastTip = "";
  function report(text: string) {
    clearTimeout(tipTimer);
    if (text === lastTip) text += "\u00A0"; // so a screen reader says it again
    lastTip = text;
    tip.textContent = text;
    tipTimer = window.setTimeout(() => (tip.textContent = ""), 2000);
  }
  const address = () => `${location.origin}${data.prefix ?? ""}/${picked[0]}`;
  function copyText() {
    const parts: string[] = [];
    for (const key of picked) {
      const section = track.querySelector(`.ayat section[data-ayah="${key}"]`);
      const arabic = section?.querySelector<HTMLElement>(":scope > p[lang=ar]")?.textContent;
      if (arabic) parts.push(`${arabic} (${key})`);
    }
    const translations = picked.map((key) => track.querySelector(`.ayat section[data-ayah="${key}"] > p[lang]:not([lang=ar])`)?.textContent).filter(Boolean);
    const credit = [...(track.querySelector(".slide:not([aria-hidden]) .tr-credit")?.parentElement?.querySelectorAll(".tr-credit") ?? [])].map((c) => c.textContent).join(" · ");
    const range = picked.length > 1 ? `${picked[0]}-${picked.at(-1)!.split(":")[1]}` : picked[0];
    return [...parts, "", ...(translations.length ? [...translations, ""] : []), `${data.site} ${range}: ${address()}`, "Teks Al-Quran / Quran text: Tanzil Project, https://tanzil.net", ...(translations.length && credit ? [credit] : [])].join("\n");
  }
  byId("copy-ayah")!.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(copyText());
      report(tools.dataset.copiedText!);
    } catch {
      report(tools.dataset.failedText!);
    }
  });
  byId("share-ayah")!.addEventListener("click", async () => {
    const shared = { title: `${data.site} ${picked[0]}`, text: copyText(), url: address() };
    if (navigator.share && (!navigator.canShare || navigator.canShare(shared))) {
      try {
        await navigator.share(shared);
      } catch { /* closed by the reader */ }
      return;
    }
    try {
      await navigator.clipboard.writeText(shared.url);
      report(tools.dataset.linkText!);
    } catch {
      report(tools.dataset.failedText!);
    }
  });
  byId("next-ayah")!.addEventListener("click", () => {
    const all = order(), next = all[all.indexOf(picked.at(-1)!) + 1];
    if (next) {
      const first = picked[0]!;
      open = next;
      picked = [first];
      pick(next, true);
      choose(picked);
    }
  });
  note.addEventListener("input", () => {
    const notes = read("quran_notes", isRecord) ?? {};
    if (note.value.trim()) notes[open] = note.value;
    else delete notes[open];
    store("quran_notes", JSON.stringify(notes));
  });

  const asked = data.ayah!;
  opened(asked);
  if (location.pathname.includes(":")) {
    choose(asked);
    if (sideOn()) show(asked, null, false, true); // an ayah address opens its details in the panel
    // Only this page scrolls, never the row of pages.
    const slide = slides[current - 1]!, mark = slide.querySelector("rect.mark");
    // The ayah above the page is what the address asked for, unless a link leads on to the page itself (#mushaf).
    const toPage = location.hash === "#mushaf", own = slide.querySelector<HTMLElement>(".own-ayah");
    if (toPage) {
      slide.scrollTop += byId("mushaf")!.getBoundingClientRect().top - slide.getBoundingClientRect().top;
      history.replaceState(null, "", location.pathname + location.search);
    }
    if (mark && (toPage || !own?.offsetHeight)) {
      const at = mark.getBoundingClientRect(), box = slide.getBoundingClientRect();
      if (at.bottom > box.bottom) slide.scrollTop += at.top - box.top - box.height / 4;
    }
  }
  around();
}

// Date notes, saved as the old site did: { "2026-12-22": "text" }, by the reader's own calendar day.
const isDateKey = (k: string) => /^\d{4}-\d{2}-\d{2}$/.test(k);
function calendar(main: HTMLElement) {
  const lang = main.dataset.lang ?? "en", sheet = byId<HTMLDialogElement>("day")!, note = byId<HTMLTextAreaElement>("day-note")!;
  const islamic = (() => {
    for (const c of ["islamic-umalqura", "islamic-civil"]) {
      const f = new Intl.DateTimeFormat(`${lang}-u-ca-${c}`, { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" });
      if (f.resolvedOptions().calendar === c) return f;
    }
    return null;
  })();
  const islamicDay = islamic && new Intl.DateTimeFormat(`${lang}-u-ca-${islamic.resolvedOptions().calendar}-nu-arab`, { day: "numeric", timeZone: "UTC" });
  const islamicMonth = islamic && new Intl.DateTimeFormat(`${lang}-u-ca-${islamic.resolvedOptions().calendar}`, { month: "long", year: "numeric", timeZone: "UTC" });
  const utc = (y: number, m: number, d: number) => new Date(Date.UTC(y, m, d));
  const keyOf = (d: Date) => d.toISOString().slice(0, 10);
  const long = new Intl.DateTimeFormat(lang, { weekday: "long", day: "numeric", month: "long", year: "numeric", timeZone: "UTC" });
  const marks = () => Object.fromEntries(Object.entries(read("quran_date_marks", isRecord) ?? {}).filter(([k, v]) => isDateKey(k) && typeof v === "string" && v)) as Record<string, string>;
  const now = new Date(), today = keyOf(utc(now.getFullYear(), now.getMonth(), now.getDate()));
  let year = now.getFullYear(), month = now.getMonth(), open = "";

  const head = main.querySelector("thead tr")!, short = new Intl.DateTimeFormat(lang, { weekday: "short", timeZone: "UTC" });
  for (let d = 0; d < 7; d++) {
    const th = document.createElement("th");
    th.scope = "col";
    th.textContent = short.format(utc(2023, 0, 1 + d)); // 1 January 2023 was a Sunday
    head.append(th);
  }

  function draw() {
    const saved = marks(), first = utc(year, month, 1), days = new Date(Date.UTC(year, month + 1, 0)).getUTCDate();
    const title = byId("month")!;
    title.querySelector("span")!.textContent = new Intl.DateTimeFormat(lang, { month: "long", year: "numeric", timeZone: "UTC" }).format(first);
    const last = utc(year, month, days);
    const a = islamicMonth?.format(first) ?? "", b = islamicMonth?.format(last) ?? "";
    title.querySelector("small")!.textContent = a === b ? a : `${a} – ${b}`;
    const body = main.querySelector("tbody")!;
    body.replaceChildren();
    let row = document.createElement("tr");
    for (let i = 0; i < first.getUTCDay(); i++) row.append(document.createElement("td"));
    for (let d = 1; d <= days; d++) {
      const date = utc(year, month, d), key = keyOf(date), cell = document.createElement("td"), b = document.createElement("button");
      b.type = "button";
      b.dataset.day = key;
      b.append(String(d));
      if (islamicDay) {
        const h = document.createElement("small");
        h.textContent = islamicDay.format(date);
        h.lang = "ar";
        h.className = "hijri";
        b.append(h);
      }
      let label = long.format(date) + (islamic ? `, ${islamic.format(date)}` : "");
      if (saved[key]) {
        b.classList.add("noted");
        label += `, ${main.dataset.hasNote}`;
      }
      if (key === today) b.setAttribute("aria-current", "date");
      b.setAttribute("aria-label", label);
      cell.append(b);
      row.append(cell);
      if (date.getUTCDay() === 6 || d === days) {
        body.append(row);
        row = document.createElement("tr");
      }
    }
    const list = byId("marks")!, items = Object.entries(saved).sort((x, y) => y[0].localeCompare(x[0]));
    list.hidden = items.length === 0;
    list.querySelector("ul")!.replaceChildren(...items.map(([key, text]) => {
      const li = document.createElement("li"), b = document.createElement("button"), p = document.createElement("p");
      const [y, m, d] = key.split("-").map(Number) as [number, number, number];
      b.type = "button";
      b.dataset.day = key;
      b.textContent = long.format(utc(y, m - 1, d));
      p.className = "whitespace-pre-line";
      p.textContent = text;
      li.append(b, p);
      return li;
    }));
  }

  main.addEventListener("click", (e) => {
    const b = (e.target as Element).closest<HTMLElement>("[data-day]");
    if (!b) return;
    open = b.dataset.day!;
    const [y, m, d] = open.split("-").map(Number) as [number, number, number];
    byId("day-title")!.textContent = long.format(utc(y, m - 1, d));
    byId("day-hijri")!.textContent = islamic?.format(utc(y, m - 1, d)) ?? "";
    note.value = marks()[open] ?? "";
    byId("day-delete")!.hidden = !note.value;
    sheet.showModal();
    note.focus();
  });
  sheet.addEventListener("close", () => {
    const choice = sheet.returnValue;
    sheet.returnValue = ""; // Esc sets no value, and browsers differ on clearing the last one
    if (choice !== "save" && choice !== "delete") return;
    const all = read("quran_date_marks", isRecord) ?? {};
    if (choice === "save" && note.value.trim()) all[open] = note.value.trim();
    else delete all[open];
    store("quran_date_marks", JSON.stringify(all));
    draw(); // replaces the day buttons, so the browser cannot return focus to the one that opened the sheet
    main.querySelector<HTMLElement>(`.month [data-day="${open}"]`)?.focus();
  });
  const move = (step: number) => {
    month += step;
    year += Math.floor(month / 12);
    month = ((month % 12) + 12) % 12;
    draw();
  };
  byId("earlier")!.addEventListener("click", () => move(-1));
  byId("later")!.addEventListener("click", () => move(1));
  byId("today")!.addEventListener("click", () => {
    year = now.getFullYear();
    month = now.getMonth();
    draw();
    main.querySelector<HTMLElement>('[aria-current="date"]')?.focus();
  });
  draw();
}

// The last lesson opened, so "Continue learning" can take the reader back to it.
const lesson = document.querySelector<HTMLElement>("main[data-lesson]");
if (lesson) store("sajadah_lesson", JSON.stringify({ path: location.pathname, title: lesson.dataset.lesson }));
const kept = read("sajadah_lesson", (v): v is { path: string; title: string } => isRecord(v) && typeof v.path === "string" && /^\/(id\/)?learning\//.test(v.path) && typeof v.title === "string");
const keep = byId<HTMLAnchorElement>("keep-learning");
if (kept && keep && !lesson) {
  keep.href = kept.path;
  keep.append(`: ${kept.title}`);
  keep.hidden = false;
}

setSize(0);
dialogs();
notesDrawer(document.documentElement.lang === "id" ? "/id" : "");
menuDrawer();
const book = byId("book"), main = byId("main");
if (book) reader(book);
else if (main?.dataset.calendar !== undefined) calendar(main!);
else if (main) home(main);
document.documentElement.dataset.ready = "";
