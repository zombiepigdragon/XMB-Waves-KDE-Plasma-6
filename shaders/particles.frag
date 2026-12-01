// SPDX-License-Identifier: MIT
//
// XMB sparkle layer.
//
// The reference (ps3xmbwave/particles.js) draws ~2000 GL point sprites.
// Qt Quick's ShaderEffect cannot emit point primitives, and looping over every
// particle per pixel would be expensive, so sparkles are generated
// procedurally instead: the band is split into cells, each cell holds at most
// one sparkle that stays inside it, and each pixel only evaluates its own
// cell in two counter-drifting layers. Cost per pixel is constant and tiny,
// and the item only covers the band where sparkles appear.
//
// Output is premultiplied with alpha 0, i.e. purely additive blending.

#version 440

layout(location = 0) in vec2 qt_TexCoord0;

layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uTime;    // animation time in seconds, wrapped to [0, LOOP)
    float uDensity; // 0..1 probability of a cell holding a sparkle
    float uAlpha;   // overall sparkle brightness
    vec2 uSize;     // item size in logical pixels
};

const float TAU = 6.28318530718;
const float LOOP = 7200.0;
const float CELL = 22.0;   // px; larger than any sparkle plus its wobble
const float WRAP = 256.0;  // cells before a layer's pattern repeats
const float SIZE_BASE = 2.6;
const float SIZE_VAR = 1.5;

float qf(float w)
{
    return floor(w * LOOP / TAU + 0.5) * TAU / LOOP;
}

float qp(float rate, float period)
{
    return floor(rate * LOOP / period + 0.5) * period / LOOP;
}

// Sine-free hash (Dave Hoskins), stable across GPUs.
vec3 hash32(vec2 p)
{
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yxz + 33.33);
    return fract((p3.xxy + p3.yzz) * p3.zyx);
}

float sparkleLayer(vec2 px, float speed, float seed)
{
    // Horizontal drift, quantised so the layer loops seamlessly with uTime.
    float period = WRAP * CELL;
    float shift = fract(uTime * qp(speed, period) / period) * period;
    vec2 q = vec2(px.x + shift, px.y);
    vec2 cell = floor(q / CELL);
    vec2 local = q - cell * CELL;
    vec2 id = vec2(mod(cell.x, WRAP), cell.y) + seed * 37.0;

    vec3 h = hash32(id);
    vec3 h2 = hash32(id + 91.7);

    // Density envelope: sparkles concentrate in the middle of the band.
    float yn = ((cell.y + 0.5) * CELL) / uSize.y * 2.0 - 1.0;
    float envelope = 1.0 - smoothstep(0.45, 1.0, abs(yn));
    if (h.x >= uDensity * envelope)
        return 0.0;

    vec2 center = vec2(0.5 + (h.y - 0.5) * 0.5, 0.5 + (h.z - 0.5) * 0.4) * CELL;
    center.y += sin(qf(0.4 + h.y * 1.6) * uTime + h.x * TAU * 7.0) * CELL * 0.15;
    center.x += cos(qf(0.3 + h2.x) * uTime + h2.y * TAU) * CELL * 0.06;

    float radius = min(((pow(h2.z, 8.0) + 0.1) * SIZE_VAR + SIZE_BASE) * 0.5, 2.5);
    vec2 d = (local - center) / radius;
    float dd = dot(d, d);
    if (dd >= 1.0)
        return 0.0;

    float falloff = (1.0 - dd) * (1.0 - dd);
    float twinkle = 0.5 + 0.5 * sin(qf(0.5 + h2.x * 2.5) * uTime + h2.y * TAU * 13.0);
    return twinkle * twinkle * (0.35 + 0.65 * h.y) * falloff;
}

void main()
{
    vec2 px = qt_TexCoord0 * uSize;
    float s = sparkleLayer(px, 9.0, 0.0) + sparkleLayer(px, -6.0, 1.0) * 0.8;
    float a = clamp(s * uAlpha, 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(a, a, a, 0.0);
}
