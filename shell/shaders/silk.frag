#version 440
// Screen saver "Silk": sheets of light that fold slowly over each other.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 size; float t; };
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec3 ink(float i) {                                    // no arrays, no integer remainder: older GLSL
    i = mod(i, 7.0);
    return i < 0.5 ? vec3(0.10, 0.42, 1.0) : i < 1.5 ? vec3(0.32, 0.26, 1.0) : i < 2.5 ? vec3(0.62, 0.24, 0.98) : i < 3.5 ? vec3(1.0, 0.24, 0.62) : i < 4.5 ? vec3(1.0, 0.42, 0.30) : i < 5.5 ? vec3(0.98, 0.26, 0.55) : vec3(0.16, 0.62, 0.95);
}
void main() {
    vec2 uv = qt_TexCoord0; float asp = size.x / size.y, x = (uv.x - 0.5) * asp, y = uv.y - 0.5;
    vec3 c = mix(vec3(0.020, 0.024, 0.060), vec3(0.055, 0.022, 0.085), uv.y);
    for (int i = 0; i < 7; i++) {
        float k = float(i), s = t * (0.055 + 0.011 * k), ph = k * 1.71;
        float w = 0.25 * sin(x * 1.05 + s * 1.9 + ph) + 0.12 * sin(x * 2.3 - s * 2.6 + ph * 2.1) + 0.045 * sin(x * 4.9 + s * 3.7 + ph);
        float e = y - w * (0.75 + 0.25 * sin(s + ph)) - (k - 3.0) * 0.055;
        float fold = 0.5 + 0.5 * sin(x * 1.7 + s * 2.2 + ph * 1.3), wide = mix(0.07, 0.36, fold);
        float px = 1.0 / size.y, edge = smoothstep(-1.2 * px, 1.2 * px, e);
        float sheet = edge * exp(-e / wide * 2.4), line = exp(-abs(e) / (px * 1.3)) * 0.55 * (0.35 + 0.65 * fold);
        float pleat = 0.80 + 0.20 * sin(e / wide * 9.0 + x * 3.0 - s * 4.0);
        float h = 7.0 + k + t * 0.017 + x * 0.55; float a = floor(h);                // the colours wander from sheet to sheet
        vec3 col = mix(ink(a), ink(a + 1.0), smoothstep(0.0, 1.0, fract(h)));
        c += col * (sheet * pleat * 0.46 + line * 0.5) * (1.0 - 0.45 * sheet * c);
    }
    c = 1.0 - exp(-c * 1.35);
    c *= 1.0 - 0.32 * dot(vec2(uv.x - 0.5, y), vec2(uv.x - 0.5, y)) * 2.0;
    fragColor = vec4(c + (hash(uv * size) - 0.5) / 160.0, 1.0) * qt_Opacity;
}
