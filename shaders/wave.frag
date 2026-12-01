// SPDX-License-Identifier: MIT
//
// XMB wave ribbon - fragment stage.
//
// The ribbon is a folded sheet flattened onto the screen; its "normal" is
// reconstructed from screen-space derivatives and a fresnel term lights the
// folds (reference: ps3xmbwave/spline.js). abs() makes the result independent
// of the graphics backend's framebuffer Y orientation.

#version 440

layout(location = 0) in vec3 vPos;

layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uTime;
    float uAmplitude;
    float uTurbulence;
    float uAlpha;
    vec2 uSize;
};

const float FRESNEL_POWER = 4.0;
const float FRESNEL_SCALE = 0.5;

void main()
{
    vec3 n = cross(dFdx(vPos), dFdy(vPos));
    float len = length(n);
    float nz = len > 1e-20 ? abs(n.z) / len : 1.0;
    float fresnel = FRESNEL_SCALE * pow(1.0 - nz, FRESNEL_POWER);
    float a = clamp(fresnel * uAlpha, 0.0, 1.0) * qt_Opacity;
    // Premultiplied white.
    fragColor = vec4(a, a, a, a);
}
