// SPDX-License-Identifier: MIT
//
// XMB wave ribbon - vertex stage.
//
// GPU port of the reference spline pipeline (linkev/PlayStation-3-XMB,
// ps3xmbwave/spline-reverse.js + spline.js). The reference evaluates a
// 256x64 displacement texture on the CPU every frame; here the same terms are
// evaluated analytically per vertex so the CPU does no per-frame work beyond
// advancing a single time uniform.
//
// Every temporal frequency is quantised so the whole animation is exactly
// periodic over LOOP seconds of animation time. The host wraps uTime modulo
// LOOP, which keeps float precision high no matter how long the desktop has
// been running, without visible jumps.

#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;

layout(location = 0) out vec3 vPos;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uTime;       // animation time in seconds, wrapped to [0, LOOP)
    float uAmplitude;  // wave height multiplier (1 = reference)
    float uTurbulence; // fine perturbation multiplier (1 = reference)
    float uAlpha;      // ribbon opacity
    vec2 uSize;        // item size in logical pixels
};

out gl_PerVertex { vec4 gl_Position; };

const float PI = 3.14159265359;
const float TAU = 6.28318530718;
const float LOOP = 7200.0;

// Reference defaults (ps3xmbwave/spline-settings.js).
const float FLOW_SPEED = 0.18;
const float TIME_STEP = 1.0;
const float TENSION = 0.12;
const float DAMPING = 0.0001;
const float WAVE_LENGTH = 0.306001;
const float SPACING = 407.658;
const float BAND_AMP = 0.2;
const float BAND2_FREQ = 7.0;
const float BAND2_AMP = 0.025;
const float TRAVEL_SPEED1 = 0.25;
const float TRAVEL_AMP1 = 0.014;
const float TRAVEL_SPEED2 = 0.15;
const float TRAVEL_AMP2 = 0.008;
const float PERTURBATION = 0.0998587;
const float PERT_SCALE = 0.07;
const float WAVE_COS_AMP = 0.09;
const float WAVE_BIAS = -0.1;
const float WAVE_HEIGHT = 0.5;
const float SOFT_CLIP = 0.22;
const float PIPELINE_BLEND = 0.45;
const float Z_DETAIL = 0.08;
const float FFD1_X = 5.67726;
const float FFD2_Z = 2.88782;
const float FFD_Y_AMP = 0.05;
const float FFD_Z_AMP = 0.06;

const float FLOW = FLOW_SPEED * TIME_STEP;
// Horizontal drift of the z-detail lookup (reference: uv2.x -= t * flowSpeed * 0.04).
const float DETAIL_DRIFT = FLOW_SPEED * 0.04 * TIME_STEP;

// Snap an angular frequency so that it completes a whole number of cycles per LOOP.
float qf(float w)
{
    return floor(w * LOOP / TAU + 0.5) * TAU / LOOP;
}

// tanh() is not available in GLSL 1.20 / ES 1.00 targets.
float softTanh(float x)
{
    float e = exp(-2.0 * abs(x));
    return sign(x) * (1.0 - e) / (1.0 + e);
}

// Analytic equivalent of one texel of the reference displacement texture.
// `drift` slides the lookup horizontally over time (u units per second).
float displacement(vec2 uv, float drift)
{
    // The reference samples 28 control points and evaluates a uniform cubic
    // B-spline over them; this maps u onto the control-point domain.
    float x = (uv.x * 25.0 + 1.0) / 27.0;
    float z = uv.y * 2.0 - 1.0;
    float cx = drift * 25.0 / 27.0;
    float t = uTime;

    // "reCore" terms.
    float band = sin(z * 1.7 + x * 6.2 + qf(FLOW * 0.25 - 6.2 * cx) * t) * BAND_AMP;
    float band2 = cos(z * BAND2_FREQ + x * 4.8 + qf(FLOW * 0.09 - 4.8 * cx) * t) * BAND2_AMP;
    // The reference also adds a small term sampled from its synthetic
    // descriptor kernel. Its values are effectively per-control-point noise
    // that the B-spline and linear texture filtering smooth away; evaluated
    // analytically it only adds hard, aliased strands, so it is omitted.
    float reCore = band + band2;

    // "legacy" terms.
    float k1 = PI * 1.3;
    float k2 = PI * 2.8;
    float ps = SPACING * 0.01;
    float kp = (4.0 + WAVE_LENGTH * 2.0) * ps;
    float travel1 = sin(x * k1 + z * 0.8 + qf(-FLOW * TRAVEL_SPEED1 - k1 * cx) * t) * TRAVEL_AMP1 * TENSION;
    float travel2 = sin(x * k2 - z * 1.2 + qf(FLOW * TRAVEL_SPEED2 - k2 * cx) * t) * TRAVEL_AMP2;
    // 0.92 approximates the B-spline's attenuation of this higher-frequency term.
    float pert = PERTURBATION * PERT_SCALE * uTurbulence * 0.92
               * sin(x * kp + z * 4.0 * ps + qf(-FLOW * 0.6 * ps - kp * cx) * t);
    float legacy = travel1 + travel2 + pert;

    return mix(legacy, reCore, PIPELINE_BLEND);
}

void main()
{
    vec2 uv = qt_MultiTexCoord0;
    float t = uTime;

    vec3 p = vec3(uv.x * 2.0 - 1.0, 0.0, uv.y * 2.0 - 1.0);
    p.y = displacement(uv, 0.0) * uAmplitude;

    // Free-form deformation wobble.
    p.y += sin(p.x * FFD1_X + qf(FLOW_SPEED) * t) * FFD_Y_AMP;
    p.z += cos(p.z * FFD2_Z + qf(FLOW_SPEED) * t) * FFD_Z_AMP;

    float swell = cos(p.x * 2.0 - qf(0.5 * TIME_STEP) * t) * WAVE_COS_AMP * (1.0 - DAMPING);
    swell += TENSION * sin(p.x * WAVE_LENGTH + qf(FLOW * 0.25) * t);
    float structured = PERTURBATION * PERT_SCALE * uTurbulence * (
        sin((p.x * WAVE_LENGTH * 6.0 + p.z * 0.5) * SPACING * 0.01 + qf(FLOW * 0.7) * t) * 0.5 +
        sin((p.x * WAVE_LENGTH * 10.0 - p.z * 0.8) * SPACING * 0.005 - qf(FLOW * 0.35) * t) * 0.25);
    float total = ((swell + structured) * uAmplitude + WAVE_BIAS * (1.0 - DAMPING)) * WAVE_HEIGHT;
    p.y -= SOFT_CLIP * softTanh(total / SOFT_CLIP);

    p.z -= displacement(uv, DETAIL_DRIFT) * Z_DETAIL;

    vPos = p;
    vec2 px = vec2((p.x * 0.5 + 0.5) * uSize.x, (0.5 - p.y * 0.5) * uSize.y);
    gl_Position = qt_Matrix * vec4(px, 0.0, 1.0);
}
