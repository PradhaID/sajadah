// node --test internal/web/src/   (Node 22.18 or later runs TypeScript as it is)
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { methods, prayerTimes, standardMethod } from "./prayer.ts";

const read = (path: string) => readFileSync(new URL(path, import.meta.url), "utf8");

test("within a minute of Kemenag's timetable, and mostly equal", () => {
  let same = 0, all = 0;
  for (const c of JSON.parse(read("../../prayer/testdata/kemenag_2026.json")).cities) {
    for (const [date, ...times] of c.days) {
      const { at, estimated } = prayerTimes(Date.parse(date), c.lat, c.lng, methods.kemenag!, c.offset * 60);
      assert.equal(estimated, false);
      times.forEach((want: string, i: number) => {
        const off = Math.abs(at[i]! - Date.parse(`${date}T${want}Z`) + c.offset * 3600000) / 60000;
        assert.ok(off <= 1, `${c.name} ${date} time ${i} is ${off} minutes away`);
        all++;
        if (off === 0) same++;
      });
    }
  }
  assert.equal(all, 5 * 15 * 7);
  assert.ok(same / all > 0.9);
});

// The app's cases, from the adhan library 4.4.6 (MIT) with its own minute adjustments set to zero.
test("the other methods agree with an independent library within a minute", () => {
  const cases: [string, number, number, number, string][] = [
    ["isna", 40.7128, -74.006, -4, "2026-06-21T07:45 2026-06-21T09:25 2026-06-21T16:58 2026-06-21T20:58 2026-06-22T00:31 2026-06-22T02:11"],
    ["isna", 40.7128, -74.006, -5, "2026-12-21T10:54 2026-12-21T12:17 2026-12-21T16:54 2026-12-21T19:14 2026-12-21T21:32 2026-12-21T22:54"],
    ["makkah", 21.4225, 39.8262, 3, "2026-03-20T02:09 2026-03-20T03:25 2026-03-20T09:28 2026-03-20T12:53 2026-03-20T15:32 2026-03-20T17:02"],
    ["egypt", 30.0444, 31.2357, 3, "2026-09-01T02:02 2026-09-01T03:32 2026-09-01T09:55 2026-09-01T13:28 2026-09-01T16:18 2026-09-01T17:38"],
    ["mwl", 41.0082, 28.9784, 3, "2026-10-05T02:33 2026-10-05T04:05 2026-10-05T09:53 2026-10-05T13:06 2026-10-05T15:40 2026-10-05T17:06"],
  ];
  for (const [method, lat, lng, offset, times] of cases) {
    const { at } = prayerTimes(Date.parse(times.slice(0, 10)), lat, lng, methods[method]!, offset * 60);
    assert.equal(at[0], null);
    times.split(" ").forEach((want, i) => assert.ok(Math.abs(at[i + 1]! - Date.parse(`${want}Z`)) <= 60000, `${method} ${want}`));
  }
});

test("far north, the date line, Ramadan and later Asr", () => {
  const day = (date: string, lat: number, lng: number, m: string, offset: number, shadow = 1, ramadan = false) =>
    prayerTimes(Date.parse(date), lat, lng, methods[m]!, offset * 60, shadow, ramadan);
  assert.equal(day("2026-06-21", 60, 10, "mwl", 2).estimated, true);
  assert.deepEqual(day("2026-06-21", 70, 20, "mwl", 2).at.map((t) => t !== null), [false, false, false, true, true, false, false]);
  assert.deepEqual(day("2026-12-21", 75, 20, "makkah", 1).at.map((t) => t !== null), [false, false, false, true, false, false, false]);
  for (const [lng, offset] of [[-171.8, 13], [179, 12], [-157.9, -10], [106.8, 7]] as const) {
    const noon = new Date(day("2026-03-05", -13.8, lng, "mwl", offset).at[3]! + offset * 3600000);
    assert.deepEqual([noon.getUTCDate(), Math.floor(noon.getUTCHours() / 3)], [5, 4], String(lng));
  }
  const makkah = day("2026-02-20", 21.4, 39.8, "makkah", 3, 1, true).at;
  assert.equal(makkah[6]! - makkah[5]!, 120 * 60000);
  assert.ok(day("2026-02-20", -6.2, 106.8, "kemenag", 7, 2).at[4]! > day("2026-02-20", -6.2, 106.8, "kemenag", 7).at[4]!);
});

test("the standard method follows the clock", () => {
  const want = { "Asia/Jakarta": "kemenag", "Asia/Jayapura": "kemenag", "America/New_York": "isna", "America/Sao_Paulo": "mwl", "Asia/Riyadh": "makkah", "Europe/London": "mwl" };
  for (const [zone, method] of Object.entries(want)) assert.equal(standardMethod(zone), method);
});
