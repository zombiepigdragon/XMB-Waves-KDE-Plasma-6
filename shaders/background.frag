// SPDX-License-Identifier: MIT
//
// Angled two-colour background gradient with smoothstep easing
// (reference: ps3xmbwave/spline.js background pass), plus ordered dithering
// so dark night gradients do not band on 8-bit outputs.

#version 440

layout(location = 0) in vec2 qt_TexCoord0;

layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 colorStart;
    vec4 colorEnd;
    vec2 direction; // unit vector, Y pointing down
    float tMin;
    float tSpan;
};

void main()
{
    float t = dot(qt_TexCoord0, direction);
    float u = clamp((t - tMin) / max(tSpan, 1e-6), 0.0, 1.0);
    float g = u * u * (3.0 - 2.0 * u);
    vec3 c = mix(colorStart.rgb, colorEnd.rgb, g);

    // Interleaved gradient noise, +-0.5 LSB.
    float n = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
    c += (n - 0.5) / 255.0;

    fragColor = vec4(c, 1.0) * qt_Opacity;
}
