#version 440
// The weather behind the text: rain, snow, drifting cloud, stars. Only light and dark on top of the window's glass, never a sheet of its own.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 size;
    float rain;     // 0…1
    float snow;
    float cloud;
    float stars;
    float slant;    // wind, −1…1
    float dark;
};
float h1(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float drops(vec2 p, float w, float len, float v) {
    p.x += p.y * slant * 0.35;
    float c = floor(p.x / w), r = h1(vec2(c, 7.0));
    float y = p.y / len - t * v * (0.75 + 0.5 * r) - r * 40.0, n = h1(vec2(c, floor(y)));
    float x = abs(fract(p.x / w) - 0.5 - (n - 0.5) * 0.6) * w, f = fract(y);
    return step(0.45, n) * smoothstep(1.0, 0.2, x) * smoothstep(0.0, 0.34, f) * smoothstep(0.40, 0.36, f);
}
float flakes(vec2 p, float w, float v) {
    p.x += sin(p.y * 0.012 + t * 0.6) * 12.0 + p.y * slant * 0.3; p.y -= t * v;
    vec2 c = floor(p / w), f = fract(p / w) - 0.5; float r = h1(c + 3.0);
    vec2 o = (vec2(h1(c), h1(c + 9.0)) - 0.5) * 0.7;
    return step(0.35, r) * smoothstep(1.0, 0.0, length(f - o) * w / (1.2 + 2.0 * r));
}
void main() {
    vec2 p = qt_TexCoord0 * size; float a = 0.0, shade = 0.0;
    if (rain > 0.0) a += (drops(p, 13.0, 150.0, 5.2) * 0.30 + drops(p + 90.0, 21.0, 230.0, 5.0) * 0.42) * (0.35 + 0.65 * rain);
    if (snow > 0.0) a += (flakes(p, 34.0, 26.0) * 0.45 + flakes(p + 50.0, 60.0, 44.0) * 0.75) * (0.4 + 0.6 * snow);
    if (stars > 0.0) {
        vec2 c = floor(p / 46.0), f = fract(p / 46.0) - 0.5; float r = h1(c);
        vec2 o = (vec2(h1(c + 5.0), h1(c + 11.0)) - 0.5) * 0.8;
        a += stars * step(0.62, r) * smoothstep(1.0, 0.0, length(f - o) * 46.0 / (0.7 + r)) * (0.35 + 0.35 * sin(t * (0.6 + r * 1.6) + r * 40.0)) * (1.0 - qt_TexCoord0.y);
    }
    if (cloud > 0.0) {
        vec2 q = p / vec2(420.0, 210.0) + vec2(t * 0.014, 0.0);
        float n = vn(q) * 0.55 + vn(q * 2.1 + 4.0) * 0.28 + vn(q * 4.3 + 9.0) * 0.17;
        shade = smoothstep(0.48, 0.86, n) * cloud * (1.0 - 0.75 * qt_TexCoord0.y) * (dark > 0.5 ? 0.13 : 0.34);
    }
    a = clamp(a, 0.0, 0.8);
    fragColor = vec4(vec3(a + shade * (1.0 - a)), a + shade * (1.0 - a)) * qt_Opacity;
}
