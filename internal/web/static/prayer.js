export const methods = {
    kemenag: { fajr: 20, isha: 18, kemenag: true },
    mwl: { fajr: 18, isha: 17 },
    isna: { fajr: 15, isha: 15 },
    egypt: { fajr: 19.5, isha: 17.5 },
    makkah: { fajr: 18.5, isha: 0, ishaMinutes: 90 },
    karachi: { fajr: 18, isha: 18 },
    tehran: { fajr: 17.7, isha: 14, maghrib: 4.5 },
};
const sin = (d) => Math.sin((d * Math.PI) / 180), cos = (d) => Math.cos((d * Math.PI) / 180);
const degrees = (r) => (r * 180) / Math.PI;
function sun(jd) {
    const n = jd - 2451545;
    const g = 357.529 + 0.98560028 * n, q = 280.459 + 0.98564736 * n;
    const l = q + 1.915 * sin(g) + 0.02 * sin(2 * g), e = 23.439 - 0.00000036 * n;
    const ra = degrees(Math.atan2(cos(e) * sin(l), cos(l))) / 15;
    return { dec: degrees(Math.asin(sin(e) * sin(l))), eq: ((((q / 15 - ra + 12) % 24) + 24) % 24) - 12 };
}
export function prayerTimes(date, lat, lng, method, offset, asrShadow = 1, ramadan = false) {
    const midnight = date - Math.floor((12 - lng / 15 + offset / 60) / 24) * 86400000;
    const jd = midnight / 86400000 + 2440587.5, horizon = method.kemenag ? 1 : 0.833;
    const noonNear = (h) => 12 - lng / 15 - sun(jd + h / 24).eq;
    const noon = noonNear(noonNear(12));
    const at = (altitude, side) => {
        let h = noon + side * 6;
        for (let i = 0; i < 4; i++) {
            const { dec } = sun(jd + h / 24), x = (sin(altitude) - sin(dec) * sin(lat)) / (cos(dec) * cos(lat));
            if (!(Math.abs(x) <= 1))
                return null;
            h = noonNear(h) + (side * degrees(Math.acos(x))) / 15;
        }
        return h;
    };
    const sunrise = at(-horizon, -1), sunset = at(-horizon, 1);
    const gap = Math.abs(lat - sun(jd + noon / 24).dec);
    const asr = gap >= 90 ? null : at(degrees(Math.atan(1 / (asrShadow + Math.tan((gap * Math.PI) / 180)))), 1);
    let estimated = false;
    const twilight = (angle, side) => {
        if (sunrise === null || sunset === null)
            return null;
        const edge = side < 0 ? sunrise : sunset, h = at(-angle, side), most = (angle / 60) * (24 - (sunset - sunrise));
        if (h !== null && Math.abs(h - edge) <= most)
            return h;
        estimated = true;
        return edge + side * most;
    };
    const fajr = twilight(method.fajr, -1);
    const maghrib = method.maghrib === undefined ? sunset : twilight(method.maghrib, 1);
    const isha = method.ishaMinutes === undefined ? twilight(method.isha, 1) : maghrib === null ? null : maghrib + (method.ishaMinutes + (ramadan ? 30 : 0)) / 60;
    const put = (h, i) => {
        if (h === null)
            return null;
        const m = h * 60;
        return midnight + 60000 * (!method.kemenag ? Math.round(m) : i === 2 ? Math.floor(m) - 2 : Math.ceil(m) + (i === 3 ? 3 : 2));
    };
    const times = [null, fajr, sunrise, noon, asr, maghrib, isha].map(put);
    if (method.kemenag && times[1] != null)
        times[0] = times[1] - 600000;
    return { at: times, estimated };
}
export function standardMethod(zone) {
    if (/^Asia\/(Jakarta|Pontianak|Makassar|Ujung_Pandang|Jayapura)$/.test(zone))
        return "kemenag";
    if (/^(US|Canada)\/|^America\/(New_York|Detroit|Chicago|Denver|Boise|Phoenix|Los_Angeles|Anchorage|Toronto|Montreal|Halifax|Winnipeg|Regina|Edmonton|Vancouver|St_Johns|Indiana|Kentucky)|^Pacific\/Honolulu$/.test(zone))
        return "isna";
    if (/^Asia\/(Karachi|Kolkata|Calcutta|Dhaka|Kabul)$/.test(zone))
        return "karachi";
    return { "Africa/Cairo": "egypt", "Asia/Riyadh": "makkah", "Asia/Tehran": "tehran" }[zone] ?? "mwl";
}
const SVG = "http://www.w3.org/2000/svg", DAY = 86400000, FIVE = [1, 3, 4, 5, 6];
function start(main) {
    const byId = (id) => document.getElementById(id);
    const lang = main.dataset.lang, names = main.dataset.names.split(","), say = main.dataset;
    const key = "sajadah_prayer";
    let saved = {};
    try {
        const v = JSON.parse(localStorage.getItem(key) ?? "{}");
        if (typeof v === "object" && v && !Array.isArray(v))
            saved = v;
    }
    catch {
    }
    const save = () => {
        try {
            localStorage.setItem(key, JSON.stringify(saved));
        }
        catch {
        }
    };
    const city = say.slug ? { lat: Number(say.lat), lng: Number(say.lng), offset: Number(say.offset) * 60 } : null;
    const position = () => {
        const { lat, lng } = saved;
        return typeof lat === "number" && typeof lng === "number" && Math.abs(lat) <= 90 && Math.abs(lng) <= 180 ? { lat, lng } : null;
    };
    const method = () => (city ? "kemenag" : saved.method && Object.hasOwn(methods, saved.method) ? saved.method : standardMethod(Intl.DateTimeFormat().resolvedOptions().timeZone));
    const today = () => {
        const now = new Date();
        return city ? Math.floor((now.getTime() + city.offset * 60000) / DAY) * DAY : Date.UTC(now.getFullYear(), now.getMonth(), now.getDate());
    };
    const offsetOn = (date) => {
        const d = new Date(date);
        return city?.offset ?? -new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate(), 12).getTimezoneOffset();
    };
    let hijri = null;
    try {
        hijri = new Intl.DateTimeFormat("en-u-ca-islamic-umalqura", { month: "numeric", timeZone: "UTC" });
    }
    catch {
    }
    const day = (date) => {
        const at = city ?? position();
        return prayerTimes(date, at.lat, at.lng, methods[method()], offsetOn(date), saved.asr === 2 && !city ? 2 : 1, hijri?.format(date) === "9");
    };
    const clock = (t) => {
        if (t === null)
            return "—";
        const d = new Date(t);
        return new Date(t + (city?.offset ?? -d.getTimezoneOffset()) * 60000).toISOString().slice(11, 16);
    };
    let drawn = city ? Date.parse(say.date) : 0;
    const el = (name, text, scope = "") => {
        const e = document.createElement(name);
        e.textContent = text;
        if (scope)
            e.setAttribute("scope", scope);
        return e;
    };
    function tables() {
        drawn = today();
        const long = new Intl.DateTimeFormat(lang === "id" ? "id" : "en-GB", { dateStyle: "full", timeZone: "UTC" });
        const short = new Intl.DateTimeFormat(lang === "id" ? "id" : "en-GB", { weekday: "short", day: "numeric", month: "short", timeZone: "UTC" });
        const shown = [0, 1, 2, 3, 4, 5, 6].filter((i) => i > 0 || methods[method()].kemenag), first = day(drawn);
        const { lat, lng } = position();
        byId("prayer-place").textContent = `${lat.toFixed(3)}, ${lng.toFixed(3)}`;
        byId("prayer-date").textContent = long.format(drawn);
        byId("prayer-today").replaceChildren(...shown.map((i) => {
            const li = document.createElement("li");
            li.dataset.time = String(i);
            const icon = document.createElementNS(SVG, "svg"), use = document.createElementNS(SVG, "use");
            icon.setAttribute("class", "icon");
            icon.setAttribute("aria-hidden", "true");
            use.setAttribute("href", `#time-${i}`);
            icon.append(use);
            li.append(icon, el("span", names[i]), el("b", clock(first.at[i] ?? null)));
            return li;
        }));
        const table = byId("prayer-month"), row = document.createElement("tr");
        row.append(...[say.day, ...shown.map((i) => names[i])].map((n) => el("th", n, "col")));
        table.querySelector("thead").replaceChildren(row);
        table.querySelector("tbody").replaceChildren(...Array.from({ length: 30 }, (_, n) => {
            const date = drawn + n * DAY, at = day(date).at, tr = document.createElement("tr");
            tr.append(el("th", short.format(date), "row"), ...shown.map((i) => el("td", clock(at[i] ?? null))));
            return tr;
        }));
        byId("prayer-estimated").hidden = !first.estimated;
        byId("prayer-missing").hidden = first.at[2] !== null;
        byId("prayer-kemenag").hidden = !methods[method()].kemenag;
        byId("prayer-calculated").hidden = !!methods[method()].kemenag;
        byId("prayer").hidden = byId("prayer-options").hidden = false;
    }
    function next() {
        if (!city && !position())
            return;
        if (today() !== drawn) {
            if (city)
                return location.reload();
            tables();
        }
        const now = Date.now();
        let best = null;
        for (const date of [drawn - DAY, drawn, drawn + DAY]) {
            const { at } = day(date);
            for (const i of FIVE) {
                const t = at[i];
                if (t != null && t > now && (!best || t < best.at))
                    best = { i, at: t, date };
            }
        }
        const card = byId("prayer-next");
        card.hidden = !best;
        if (!best)
            return;
        const left = Math.ceil((best.at - now) / 60000), h = Math.floor(left / 60);
        card.querySelector("b").textContent = `${names[best.i]} ${clock(best.at)}`;
        card.querySelector("small").textContent = (h ? say.hours : say.minutes).replace("{h}", String(h)).replace("{m}", String(left % 60));
        for (const li of document.querySelectorAll("#prayer-today li"))
            li.toggleAttribute("data-next", best.date === drawn && li.dataset.time === String(best.i));
    }
    if (city) {
        saved.city = say.slug;
        save();
    }
    else {
        const message = byId("prayer-message"), button = byId("prayer-locate");
        const find = (asked) => {
            if (!navigator.geolocation) {
                message.textContent = say.failed;
                return;
            }
            button.disabled = true;
            if (asked)
                message.textContent = say.finding;
            navigator.geolocation.getCurrentPosition(({ coords }) => {
                button.disabled = false;
                message.textContent = "";
                saved.lat = Math.round(coords.latitude * 1000) / 1000;
                saved.lng = Math.round(coords.longitude * 1000) / 1000;
                save();
                tables();
                next();
                if (asked)
                    byId("prayer-title").focus();
            }, (e) => {
                button.disabled = false;
                if (!asked)
                    return;
                message.textContent = e.code === e.PERMISSION_DENIED ? say.denied : say.failed;
                message.scrollIntoView({ block: "start", behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth" });
            }, { maximumAge: 600000, timeout: 15000 });
        };
        button.addEventListener("click", () => find(true));
        const choose = byId("prayer-method"), asr = byId("prayer-asr");
        choose.value = method();
        asr.value = saved.asr === 2 ? "2" : "1";
        for (const s of [choose, asr])
            s.addEventListener("change", () => {
                saved.method = choose.value;
                saved.asr = Number(asr.value);
                save();
                tables();
                next();
            });
        byId("prayer-forget").addEventListener("click", () => {
            delete saved.lat;
            delete saved.lng;
            save();
            byId("prayer").hidden = byId("prayer-options").hidden = true;
            button.focus();
        });
        const last = document.querySelector(`#cities a[data-city="${CSS.escape(String(saved.city))}"]`);
        if (last) {
            const a = byId("prayer-last");
            a.href = last.href;
            a.textContent = `${a.textContent}: ${last.querySelector("b").textContent}`;
            a.hidden = false;
        }
        if (position()) {
            tables();
            navigator.permissions?.query({ name: "geolocation" }).then((p) => p.state === "granted" && find(false), () => { });
        }
    }
    next();
    setInterval(next, 15000);
}
if (typeof document !== "undefined") {
    const main = document.querySelector("main[data-prayer]");
    if (main)
        start(main);
}
