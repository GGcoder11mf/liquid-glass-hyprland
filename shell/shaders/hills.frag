#version 440
// "Glass Hills": the rice's own wallpaper, drawn live. Colours come from Wall.palette (time of day), so it
// costs nothing between changes. part 0 = whole picture, 1 = only the hills (transparent sky): the depth
// clock is drawn between the two.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    vec4 skyTop, skyMid, skyLow, h0, h1, h2, h3, h4, h5, sun;   // sun.a = glow strength
    vec2 sunPos; vec2 res; float stars; float part;
};
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void layer(inout vec4 c, vec2 uv, float edge, vec3 col, vec3 lit, float depth) {
    float run = dFdx(edge) * res.y;
    float d = (uv.y - edge) * res.y / sqrt(1.0 + run * run);   // px from the crest, square to it (steep slopes stay smooth)
    float a = smoothstep(-1.0, 1.0, d);
    if (a <= 0.0) return;
    float slope = dFdx(edge) * res.x;
    float side = clamp(0.5 - slope * 0.0009 * res.x / 1920.0 * sign(sunPos.x - uv.x) , 0.0, 1.0);
    vec3 k = mix(col * 1.16, col * 0.50, smoothstep(0.0, depth, uv.y - edge));      // body falls into shade
    k += lit * (0.55 * exp(-abs(d - 0.8) / 2.2) + 0.20 * exp(-d / 26.0)) * mix(0.55, 1.2, side);   // light catching the crest
    k += lit * 0.10 * exp(-d / 150.0);
    c = vec4(mix(c.rgb, k, a), c.a + a * (1.0 - c.a));          // c is premultiplied
}
void main() {
    vec2 uv = qt_TexCoord0;
    float asp = res.x / res.y;
    vec4 c = vec4(0.0);
    if (part < 0.5) {
        vec3 s = mix(skyTop.rgb, skyMid.rgb, smoothstep(0.0, 0.42, uv.y));
        s = mix(s, skyLow.rgb, smoothstep(0.34, 0.80, uv.y));
        vec2 p = (uv - sunPos) * vec2(asp, 1.0);
        float r = length(p);
        s += sun.rgb * sun.a * (0.55 * exp(-r * 3.2) + 0.25 * exp(-r * 9.0));
        s = mix(s, mix(sun.rgb, vec3(1.0), 0.55), smoothstep(0.036, 0.0335, r) * min(1.0, sun.a * 1.6));
        vec2 g = uv * vec2(asp, 1.0) * 95.0, id = floor(g);
        float h = hash(id);
        vec2 o = vec2(hash(id + 7.1), hash(id + 3.7)) * 0.7 + 0.15;
        s += stars * step(0.90, h) * smoothstep(0.075 * h, 0.0, length(fract(g) - o)) * (1.0 - smoothstep(0.35, 0.62, uv.y)) * (0.35 + 0.65 * hash(id + 1.3));
        c = vec4(s, 1.0);
    }
    float x = uv.x;
    vec3 L = mix(sun.rgb, vec3(1.0), 0.25) * (0.35 + 0.65 * min(1.0, sun.a));
    // the peak that rises in front of the clock, then the rolling hills
    float e0 = 0.60 - 0.33 * exp(-pow((x - 0.665) / 0.125, 2.0)) - 0.17 * exp(-pow((x - 0.43) / 0.14, 2.0)) + 0.012 * sin(x * 9.0 + 0.6);
    float e1 = 0.615 + 0.045 * sin(x * 4.2 + 2.6) - 0.15 * exp(-pow((x - 0.14) / 0.17, 2.0)) - 0.05 * exp(-pow((x - 0.88) / 0.12, 2.0));
    float e2 = 0.690 + 0.050 * sin(x * 5.0 + 0.4) + 0.012 * sin(x * 11.0);
    float e3 = 0.760 + 0.045 * sin(x * 4.4 + 3.4);
    float e4 = 0.835 + 0.040 * sin(x * 5.3 + 1.2);
    float e5 = 0.915 + 0.030 * sin(x * 4.0 + 4.4);
    layer(c, uv, e0, h0.rgb, L, 0.46);
    layer(c, uv, e1, h1.rgb, L, 0.34);
    layer(c, uv, e2, h2.rgb, L, 0.26);
    layer(c, uv, e3, h3.rgb, L, 0.22);
    layer(c, uv, e4, h4.rgb, L, 0.20);
    layer(c, uv, e5, h5.rgb, L, 0.16);
    c.rgb += (hash(uv * res) - 0.5) / 255.0 * 1.4 * c.a;          // dither: no banding in the sky
    fragColor = vec4(clamp(c.rgb, 0.0, 1.0), c.a) * qt_Opacity;
}
