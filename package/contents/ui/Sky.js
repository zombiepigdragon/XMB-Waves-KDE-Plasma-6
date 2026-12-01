// SPDX-License-Identifier: MIT
//
// Pure, side-effect-free logic for the XMB Waves wallpaper: colour presets,
// time-of-day and weather modelling. Kept free of QML types so it can be unit
// tested outside Plasma (see tests/sky.test.js).
.pragma library

// ---------------------------------------------------------------------------
// Monthly gradient presets, fitted from the PS3's own background textures by
// the reference project (ps3xmbwave/background-gradients-{day,night}.js).
// Colours are 0-255 RGB, angles in degrees with Y pointing down.

var MONTHS_DAY = [
    { angle: 90.25, start: [197, 197, 197], end: [201, 201, 201] },
    { angle: 67, start: [203, 158, 13], end: [219, 214, 41] },
    { angle: 106, start: [142, 190, 40], end: [104, 168, 22] },
    { angle: 136.75, start: [216, 182, 182], end: [231, 66, 117] },
    { angle: 1.5, start: [19, 108, 19], end: [24, 156, 24] },
    { angle: 148.75, start: [198, 120, 238], end: [103, 77, 161] },
    { angle: 26.5, start: [0, 167, 146], end: [10, 240, 239] },
    { angle: 62.5, start: [0, 0, 95], end: [33, 217, 255] },
    { angle: 148.5, start: [146, 44, 155], end: [217, 98, 236] },
    { angle: 128.5, start: [227, 151, 15], end: [224, 187, 2] },
    { angle: 90, start: [115, 68, 20], end: [154, 118, 47] },
    { angle: 170.5, start: [236, 68, 45], end: [214, 63, 43] }
];

var MONTHS_NIGHT = [
    { angle: 89.75, start: [181, 181, 181], end: [0, 0, 0] },
    { angle: 93.75, start: [198, 188, 128], end: [0, 0, 0] },
    { angle: 90.25, start: [152, 170, 113], end: [0, 0, 0] },
    { angle: 90.25, start: [212, 174, 182], end: [10, 8, 8] },
    { angle: 116, start: [48, 118, 48], end: [11, 3, 11] },
    { angle: 91, start: [209, 163, 225], end: [0, 0, 0] },
    { angle: 109.75, start: [16, 129, 124], end: [17, 0, 0] },
    { angle: 69.5, start: [20, 159, 176], end: [0, 0, 31] },
    { angle: 51, start: [116, 0, 153], end: [12, 0, 11] },
    { angle: 89.75, start: [216, 142, 0], end: [0, 0, 0] },
    { angle: 90, start: [131, 86, 32], end: [18, 20, 17] },
    { angle: 118.25, start: [157, 59, 44], end: [0, 0, 3] }
];

// Config enum values (must match contents/config/main.xml and config.qml).
var ColorMode = { Monthly: 0, FixedMonth: 1, Accent: 2, Custom: 3 };
var DayNightMode = { System: 0, Location: 1, Times: 2, AlwaysDay: 3, AlwaysNight: 4 };
var WeatherMode = { Off: 0, Service: 1, Manual: 2 };
var Weather = { Clear: 0, PartlyCloudy: 1, Cloudy: 2, Fog: 3, Rain: 4, Storm: 5, Snow: 6 };

// ---------------------------------------------------------------------------
// Small numeric helpers.

function clamp(v, lo, hi) {
    return Math.max(lo, Math.min(hi, v));
}

function mix(a, b, t) {
    return a + (b - a) * t;
}

function smoothstep(e0, e1, x) {
    var t = clamp((x - e0) / (e1 - e0), 0, 1);
    return t * t * (3 - 2 * t);
}

function mixRgb(a, b, t) {
    return [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
}

function rgb255(c) {
    return [c[0] / 255, c[1] / 255, c[2] / 255];
}

// RGB (0..1) <-> HSV (h in 0..1).
function rgbToHsv(c) {
    var r = c[0], g = c[1], b = c[2];
    var max = Math.max(r, g, b), min = Math.min(r, g, b);
    var d = max - min;
    var h = 0;
    if (d > 1e-9) {
        if (max === r) h = ((g - b) / d) % 6;
        else if (max === g) h = (b - r) / d + 2;
        else h = (r - g) / d + 4;
        h /= 6;
        if (h < 0) h += 1;
    }
    return [h, max > 1e-9 ? d / max : 0, max];
}

function hsvToRgb(hsv) {
    var h = hsv[0] * 6, s = hsv[1], v = hsv[2];
    var i = Math.floor(h) % 6;
    var f = h - Math.floor(h);
    var p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s);
    switch (i) {
    case 0: return [v, t, p];
    case 1: return [q, v, p];
    case 2: return [p, v, t];
    case 3: return [p, q, v];
    case 4: return [t, p, v];
    default: return [v, p, q];
    }
}

function luma(c) {
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}

function saturate(c, factor) {
    var l = luma(c);
    return [clamp(mix(l, c[0], factor), 0, 1), clamp(mix(l, c[1], factor), 0, 1), clamp(mix(l, c[2], factor), 0, 1)];
}

function scale(c, factor) {
    return [clamp(c[0] * factor, 0, 1), clamp(c[1] * factor, 0, 1), clamp(c[2] * factor, 0, 1)];
}

// ---------------------------------------------------------------------------
// Palettes.

function monthPalette(monthIndex) {
    var m = clamp(monthIndex | 0, 0, 11);
    var d = MONTHS_DAY[m], n = MONTHS_NIGHT[m];
    return {
        day: { angle: d.angle, start: rgb255(d.start), end: rgb255(d.end) },
        night: { angle: n.angle, start: rgb255(n.start), end: rgb255(n.end) }
    };
}

// Builds a PS3-style day/night pair from a single base colour.
function colorPalette(base) {
    var hsv = rgbToHsv(base);
    var h = hsv[0], s = hsv[1], v = Math.max(hsv[2], 0.35);
    return {
        day: {
            angle: 110,
            start: hsvToRgb([h, s * 0.8, Math.min(1, v * 1.15)]),
            end: hsvToRgb([h, Math.min(1, s * 1.05), v * 0.8])
        },
        night: {
            angle: 95,
            start: hsvToRgb([h, s * 0.65, v * 0.7]),
            end: hsvToRgb([h, s, 0.035])
        }
    };
}

function palette(colorMode, monthIndex, fixedMonth, baseColor) {
    switch (colorMode) {
    case ColorMode.FixedMonth:
        return monthPalette(fixedMonth - 1);
    case ColorMode.Accent:
    case ColorMode.Custom:
        return colorPalette(baseColor);
    default:
        return monthPalette(monthIndex);
    }
}

// Background gradient uniforms for an angle (see shaders/background.frag).
function gradientGeometry(angleDeg) {
    var rad = angleDeg * Math.PI / 180;
    var dx = Math.cos(rad), dy = Math.sin(rad);
    var ts = [0, dx, dy, dx + dy];
    var tMin = Math.min.apply(null, ts), tMax = Math.max.apply(null, ts);
    return { dx: dx, dy: dy, tMin: tMin, tSpan: Math.max(1e-6, tMax - tMin) };
}

// ---------------------------------------------------------------------------
// Time of day. All "day factors" are 0 (night) .. 1 (full day).

// Solar elevation in degrees (NOAA simplified algorithm, ~0.5 deg accuracy).
function solarElevation(date, latitude, longitude) {
    var ms = date.getTime();
    var jd = ms / 86400000 + 2440587.5;
    var n = jd - 2451545.0;
    var L = (280.460 + 0.9856474 * n) % 360;
    var g = ((357.528 + 0.9856003 * n) % 360) * Math.PI / 180;
    var lambda = (L + 1.915 * Math.sin(g) + 0.020 * Math.sin(2 * g)) * Math.PI / 180;
    var epsilon = (23.439 - 0.0000004 * n) * Math.PI / 180;
    var decl = Math.asin(Math.sin(epsilon) * Math.sin(lambda));
    var ra = Math.atan2(Math.cos(epsilon) * Math.sin(lambda), Math.cos(lambda));
    var gmst = (18.697374558 + 24.06570982441908 * n) % 24;
    var lst = (gmst * 15 + longitude) * Math.PI / 180;
    var ha = lst - ra;
    var lat = latitude * Math.PI / 180;
    var sinAlt = Math.sin(lat) * Math.sin(decl) + Math.cos(lat) * Math.cos(decl) * Math.cos(ha);
    return Math.asin(clamp(sinAlt, -1, 1)) * 180 / Math.PI;
}

// Civil twilight (-6 deg) to just after sunrise (+6 deg).
function dayFactorFromSun(date, latitude, longitude) {
    return smoothstep(-6, 6, solarElevation(date, latitude, longitude));
}

// Fixed sunrise/sunset clock times (minutes after local midnight) with a
// transition of `transitionMinutes` centred on each.
function dayFactorFromTimes(date, sunriseMin, sunsetMin, transitionMinutes) {
    var now = date.getHours() * 60 + date.getMinutes() + date.getSeconds() / 60;
    var half = Math.max(1, transitionMinutes) / 2;
    var afterRise = smoothstep(sunriseMin - half, sunriseMin + half, now);
    var afterSet = smoothstep(sunsetMin - half, sunsetMin + half, now);
    if (sunriseMin <= sunsetMin)
        return afterRise * (1 - afterSet);
    // "Day" spans midnight on the clock (e.g. night-shift schedules).
    return 1 - afterSet * (1 - afterRise);
}

// KNightTime schedule: list of cycles [noon, morningStart, morningEnd,
// eveningStart, eveningEnd] in unix milliseconds. Returns -1 if `nowMs` is not
// covered by the schedule (stale or empty).
function dayFactorFromSchedule(cycles, nowMs) {
    if (!cycles || cycles.length === 0) return -1;
    var covered = false;
    var first = Infinity, last = -Infinity;
    for (var i = 0; i < cycles.length; ++i) {
        var c = cycles[i];
        var ms = Number(c[1]), me = Number(c[2]), es = Number(c[3]), ee = Number(c[4]);
        first = Math.min(first, ms);
        last = Math.max(last, ee);
        if (nowMs < ms || nowMs >= ee) continue;
        covered = true;
        if (nowMs < me) return smoothstep(ms, Math.max(me, ms + 1), nowMs);
        if (nowMs < es) return 1;
        return 1 - smoothstep(es, Math.max(ee, es + 1), nowMs);
    }
    // Between an evening end and the next morning start it is night, as long
    // as we are inside the span the schedule describes.
    if (!covered && nowMs >= first && nowMs < last) return 0;
    return -1;
}

// ---------------------------------------------------------------------------
// Weather.

// Maps an XDG weather icon name (as reported by KDE's weather ions) to a
// category, or -1 when unknown.
function weatherFromIcon(icon) {
    if (!icon) return -1;
    var s = String(icon).toLowerCase();
    if (s.indexOf("storm") >= 0 || s.indexOf("thunder") >= 0) return Weather.Storm;
    if (s.indexOf("snow") >= 0 || s.indexOf("hail") >= 0 || s.indexOf("freezing") >= 0) return Weather.Snow;
    if (s.indexOf("shower") >= 0 || s.indexOf("rain") >= 0 || s.indexOf("drizzle") >= 0) return Weather.Rain;
    if (s.indexOf("fog") >= 0 || s.indexOf("mist") >= 0 || s.indexOf("haze") >= 0) return Weather.Fog;
    if (s.indexOf("few-clouds") >= 0) return Weather.PartlyCloudy;
    if (s.indexOf("cloud") >= 0 || s.indexOf("overcast") >= 0) return Weather.Cloudy;
    if (s.indexOf("clear") >= 0) return Weather.Clear;
    return -1;
}

var NEUTRAL = { saturation: 1, brightness: 1, speed: 1, amplitude: 1, turbulence: 1, waveAlpha: 1, sparkles: 1 };

var WEATHER_MODIFIERS = [
    /* Clear */        NEUTRAL,
    /* PartlyCloudy */ { saturation: 0.9, brightness: 0.97, speed: 1, amplitude: 1, turbulence: 1, waveAlpha: 1, sparkles: 0.9 },
    /* Cloudy */       { saturation: 0.6, brightness: 0.85, speed: 0.9, amplitude: 0.95, turbulence: 1, waveAlpha: 0.9, sparkles: 0.7 },
    /* Fog */          { saturation: 0.45, brightness: 0.95, speed: 0.75, amplitude: 0.85, turbulence: 0.6, waveAlpha: 0.65, sparkles: 0.5 },
    /* Rain */         { saturation: 0.7, brightness: 0.78, speed: 1.3, amplitude: 1.15, turbulence: 1.8, waveAlpha: 1.1, sparkles: 0.6 },
    /* Storm */        { saturation: 0.6, brightness: 0.62, speed: 1.7, amplitude: 1.35, turbulence: 2.8, waveAlpha: 1.2, sparkles: 0.4 },
    /* Snow */         { saturation: 0.55, brightness: 1.1, speed: 0.8, amplitude: 0.9, turbulence: 0.8, waveAlpha: 0.95, sparkles: 1.6 }
];

function weatherModifiers(category, influence) {
    var m = WEATHER_MODIFIERS[category] || NEUTRAL;
    var k = clamp(influence, 0, 1);
    var out = {};
    for (var key in NEUTRAL) out[key] = mix(1, m[key], k);
    return out;
}

// ---------------------------------------------------------------------------
// Composition.

// Combines palette, day factor and weather into renderer parameters.
//   o.palette     {day, night} from palette()
//   o.dayFactor   0..1
//   o.weather     modifiers from weatherModifiers()
//   o.speed, o.nightSpeed, o.amplitude, o.waveAlpha, o.sparkles, o.warmth  (user settings, 0..n)
function compose(o) {
    var d = clamp(o.dayFactor, 0, 1);
    var p = o.palette, w = o.weather || NEUTRAL;
    var start = mixRgb(p.night.start, p.day.start, d);
    var end = mixRgb(p.night.end, p.day.end, d);
    var angle = mix(p.night.angle, p.day.angle, d);

    // Twilight warmth peaks at the middle of each transition.
    var dusk = 4 * d * (1 - d) * clamp(o.warmth, 0, 1);
    if (dusk > 0) {
        var tint = [1 + 0.30 * dusk, 1 - 0.04 * dusk, 1 - 0.28 * dusk];
        start = [clamp(start[0] * tint[0], 0, 1), clamp(start[1] * tint[1], 0, 1), clamp(start[2] * tint[2], 0, 1)];
        end = [clamp(end[0] * tint[0], 0, 1), clamp(end[1] * tint[1], 0, 1), clamp(end[2] * tint[2], 0, 1)];
    }

    start = scale(saturate(start, w.saturation), w.brightness);
    end = scale(saturate(end, w.saturation), w.brightness);

    return {
        start: start,
        end: end,
        angle: angle,
        speed: o.speed * mix(o.nightSpeed, 1, d) * w.speed,
        amplitude: o.amplitude * w.amplitude,
        turbulence: w.turbulence,
        waveAlpha: clamp(o.waveAlpha * w.waveAlpha, 0, 1.5),
        sparkleAlpha: clamp(0.75 * w.sparkles * mix(1.15, 1, d), 0, 2),
        sparkleDensity: clamp(o.sparkles * Math.min(w.sparkles, 1.3), 0, 1)
    };
}

// Representative colour for Plasma's "accent colour from wallpaper".
// Deliberately coarse (day or night only) so the system accent - which makes
// every application repaint - changes at most twice a day.
function accentFor(p, isDay) {
    var g = isDay ? p.day : p.night;
    var c = mixRgb(g.start, g.end, isDay ? 0.5 : 0.25);
    var hsv = rgbToHsv(c);
    return hsvToRgb([hsv[0], Math.max(hsv[1], 0.35), clamp(hsv[2], 0.45, 0.85)]);
}
