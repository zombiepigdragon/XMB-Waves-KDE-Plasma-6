// SPDX-License-Identifier: MIT
// Unit tests for package/contents/ui/Sky.js. Run with: node tests/sky.test.js
"use strict";
const fs = require("fs");
const path = require("path");
const vm = require("vm");
const assert = require("assert");

const src = fs.readFileSync(path.join(__dirname, "../package/contents/ui/Sky.js"), "utf8")
    .replace(/^\.pragma library$/m, "");
const Sky = {};
vm.runInNewContext(src + "\nthis.exports = { clamp, smoothstep, rgbToHsv, hsvToRgb, palette, colorPalette, monthPalette, gradientGeometry, solarElevation, dayFactorFromSun, dayFactorFromTimes, dayFactorFromSchedule, weatherFromIcon, weatherModifiers, compose, accentFor, Weather, ColorMode };", Sky);
const S = Sky.exports;

let failures = 0;
function test(name, fn) {
    try { fn(); console.log("ok   " + name); }
    catch (e) { failures++; console.log("FAIL " + name + "\n     " + e.message); }
}
const near = (a, b, eps, msg) => assert.ok(Math.abs(a - b) <= eps, `${msg || ""} expected ${b} +- ${eps}, got ${a}`);
const at = (h, m) => { const d = new Date(2026, 5, 21, h, m, 0); return d; };

test("hsv round trip", () => {
    for (const c of [[0.2, 0.4, 0.8], [1, 0, 0], [0.5, 0.5, 0.5], [0, 0.9, 0.1]]) {
        const r = S.hsvToRgb(S.rgbToHsv(c));
        c.forEach((v, i) => near(r[i], v, 1e-9));
    }
});

test("month palettes are complete and normalised", () => {
    for (let m = 0; m < 12; m++) {
        const p = S.monthPalette(m);
        for (const g of [p.day, p.night])
            for (const c of [g.start, g.end]) c.forEach(v => assert.ok(v >= 0 && v <= 1));
    }
});

test("custom palette night is darker than day", () => {
    const p = S.colorPalette([37 / 255, 89 / 255, 179 / 255]);
    assert.ok(S.rgbToHsv(p.night.end)[2] < S.rgbToHsv(p.day.end)[2]);
});

test("gradient geometry spans unit square", () => {
    const g = S.gradientGeometry(90);
    near(g.dx, 0, 1e-9); near(g.dy, 1, 1e-9); near(g.tMin, 0, 1e-9); near(g.tSpan, 1, 1e-9);
    const g2 = S.gradientGeometry(135);
    near(g2.tSpan, Math.SQRT2, 1e-9);
});

test("solar elevation: noon high, midnight low (London, June)", () => {
    const noon = new Date(Date.UTC(2026, 5, 21, 12, 0));
    const midnight = new Date(Date.UTC(2026, 5, 21, 0, 0));
    near(S.solarElevation(noon, 51.5, 0), 62, 1.5, "noon elevation");
    assert.ok(S.solarElevation(midnight, 51.5, 0) < -10);
});

test("solar elevation: equinox equator noon near zenith", () => {
    near(S.solarElevation(new Date(Date.UTC(2026, 2, 20, 12, 7)), 0, 0), 89, 1.5);
});

test("times: day, night and transitions", () => {
    near(S.dayFactorFromTimes(at(13, 0), 390, 1110, 60), 1, 1e-9);
    near(S.dayFactorFromTimes(at(2, 0), 390, 1110, 60), 0, 1e-9);
    near(S.dayFactorFromTimes(at(6, 30), 390, 1110, 60), 0.5, 1e-9);
    near(S.dayFactorFromTimes(at(18, 30), 390, 1110, 60), 0.5, 1e-9);
    near(S.dayFactorFromTimes(at(23, 0), 390, 1110, 60), 0, 1e-9);
    // Long summer day (04:00 - 22:00) must stay day in the afternoon.
    near(S.dayFactorFromTimes(at(17, 0), 240, 1320, 60), 1, 1e-9);
    // Inverted schedule: day spans midnight.
    near(S.dayFactorFromTimes(at(2, 0), 1200, 480, 60), 1, 1e-9);
    near(S.dayFactorFromTimes(at(13, 0), 1200, 480, 60), 0, 1e-9);
});

test("schedule: ramps, day, night, uncovered", () => {
    const H = 3600e3;
    const base = Date.UTC(2026, 0, 1);
    const cyc = (d) => [base + d * 24 * H + 12 * H, base + d * 24 * H + 7 * H, base + d * 24 * H + 8 * H, base + d * 24 * H + 17 * H, base + d * 24 * H + 18 * H];
    const s = [cyc(0), cyc(1)];
    near(S.dayFactorFromSchedule(s, base + 12 * H), 1, 1e-9);
    near(S.dayFactorFromSchedule(s, base + 7.5 * H), 0.5, 1e-9);
    near(S.dayFactorFromSchedule(s, base + 17.5 * H), 0.5, 1e-9);
    near(S.dayFactorFromSchedule(s, base + 22 * H), 0, 1e-9);
    assert.strictEqual(S.dayFactorFromSchedule(s, base + 72 * H), -1);
    assert.strictEqual(S.dayFactorFromSchedule([], base), -1);
});

test("weather icon mapping", () => {
    const W = S.Weather;
    assert.strictEqual(S.weatherFromIcon("weather-clear-night"), W.Clear);
    assert.strictEqual(S.weatherFromIcon("weather-few-clouds"), W.PartlyCloudy);
    assert.strictEqual(S.weatherFromIcon("weather-overcast"), W.Cloudy);
    assert.strictEqual(S.weatherFromIcon("weather-showers-scattered-day"), W.Rain);
    assert.strictEqual(S.weatherFromIcon("weather-storm"), W.Storm);
    assert.strictEqual(S.weatherFromIcon("weather-snow-rain"), W.Snow);
    assert.strictEqual(S.weatherFromIcon("weather-mist"), W.Fog);
    assert.strictEqual(S.weatherFromIcon("weather-none-available"), -1);
    assert.strictEqual(S.weatherFromIcon(""), -1);
});

test("weather influence 0 is neutral", () => {
    const m = S.weatherModifiers(S.Weather.Storm, 0);
    Object.values(m).forEach(v => near(v, 1, 1e-12));
});

test("compose: night slower and darker than day", () => {
    const p = S.palette(S.ColorMode.Monthly, 7, 1, [0, 0, 0]);
    const base = { palette: p, weather: S.weatherModifiers(0, 1), speed: 1, nightSpeed: 0.6, amplitude: 1, waveAlpha: 0.7, sparkles: 0.75, warmth: 0.3 };
    const day = S.compose(Object.assign({ dayFactor: 1 }, base));
    const night = S.compose(Object.assign({ dayFactor: 0 }, base));
    near(day.speed, 1, 1e-9); near(night.speed, 0.6, 1e-9);
    const lum = c => 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
    assert.ok(lum(night.end) < lum(day.end));
});

test("compose: storm is faster and more turbulent", () => {
    const p = S.palette(S.ColorMode.Custom, 0, 1, [0.2, 0.3, 0.7]);
    const base = { palette: p, dayFactor: 1, speed: 1, nightSpeed: 0.6, amplitude: 1, waveAlpha: 0.7, sparkles: 0.75, warmth: 0 };
    const clear = S.compose(Object.assign({ weather: S.weatherModifiers(S.Weather.Clear, 1) }, base));
    const storm = S.compose(Object.assign({ weather: S.weatherModifiers(S.Weather.Storm, 1) }, base));
    assert.ok(storm.speed > clear.speed && storm.turbulence > clear.turbulence && storm.amplitude > clear.amplitude);
});

test("accent colour is a valid mid-tone", () => {
    for (let m = 0; m < 12; m++) {
        const a = S.accentFor(S.monthPalette(m), m % 2 === 0);
        a.forEach(v => assert.ok(v >= 0 && v <= 1));
    }
});

if (failures) { console.log(failures + " test(s) failed"); process.exit(1); }
console.log("all tests passed");
