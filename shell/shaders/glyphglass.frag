#version 440
// Digits made of glass: the blurred glyph is used as a height map; its slope bends the wallpaper behind.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    vec2 res; float bend; float frost; vec4 tint; float rim;
};
layout(binding = 1) uniform sampler2D glyph;     // crisp text (alpha)
layout(binding = 2) uniform sampler2D soft;      // blurred text (alpha)
layout(binding = 3) uniform sampler2D back;      // what is behind the clock; alpha 0 where something stands in front of it (behind.frag)
// Holes are filled from ever coarser mip levels: the digits only ever bend what is really behind them.
vec3 behind(vec2 p) {
    vec4 c = textureLod(back, p, 0.0);
    for (int l = 1; l < 9 && c.a < 0.995; l++) c += (1.0 - c.a) * textureLod(back, p, float(l));
    return c.rgb / max(c.a, 1e-3);
}
void main() {
    vec2 uv = qt_TexCoord0, px = 1.0 / res;
    // 3x supersampled glyph, tent-filtered over ~1.5 px: smooth outlines without stair steps
    float a = 0.0, wa = 0.0;
    for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
        float w = (3.0 - abs(float(x))) * (3.0 - abs(float(y)));
        a += texture(glyph, uv + vec2(x, y) * px / 3.0).a * w; wa += w;
    }
    a /= wa;
    if (a < 0.003) { fragColor = vec4(0.0); return; }
    float h = texture(soft, uv).a;
    vec2 e = px * 2.0;
    vec2 g = vec2(texture(soft, uv + vec2(e.x, 0)).a - texture(soft, uv - vec2(e.x, 0)).a,
                  texture(soft, uv + vec2(0, e.y)).a - texture(soft, uv - vec2(0, e.y)).a);
    vec2 sh = g * bend * px * 60.0;
    // the bend stretches the wallpaper's pixels: average along the bend so lines stay smooth
    vec3 col = vec3(0.0);
    for (int i = -3; i <= 3; i++) {
        vec2 o = uv + sh * (1.0 + float(i) * 0.035) + vec2(-sh.y * res.y, sh.x * res.x) * px * float(i) * 0.02;
        col += vec3(behind(o + sh * 0.10).r, behind(o).g, behind(o - sh * 0.10).b);
    }
    col /= 7.0;
    if (frost > 0.0) {
        vec3 b = vec3(0.0);
        for (int i = 0; i < 12; i++) { float t = float(i) * 2.399963; b += behind(uv + sh + vec2(cos(t), sin(t)) * sqrt(float(i) + 0.5) * px * 5.0); }
        col = mix(col, b / 12.0, frost);
    }
    float slope = clamp(length(g) * 7.0, 0.0, 1.0);
    vec2 n = length(g) > 1e-4 ? normalize(g) : vec2(0.0);
    float lit = max(dot(-n, normalize(vec2(-0.55, -0.83))), 0.0), back2 = max(dot(-n, normalize(vec2(0.55, 0.83))), 0.0);
    float edge = pow(1.0 - clamp((h - 0.45) / 0.45, 0.0, 1.0), 2.0);
    col = mix(col, tint.rgb, tint.a);
    // the highlight peaks just inside the outline, so the outermost, partly covered pixels stay calm
    float in2 = 0.0;
    for (int i = 0; i < 16; i++) { float t = float(i) * 0.392699; in2 += texture(glyph, uv + vec2(cos(t), sin(t)) * px * (1.2 + 1.0 * step(0.5, fract(float(i) * 0.5)))).a; }
    edge *= smoothstep(0.45, 0.98, in2 / 16.0);
    col += rim * edge * slope * (0.95 * pow(lit, 1.3) + 0.50 * pow(back2, 1.6) + 0.12);
    fragColor = vec4(min(col, 1.0) * a, a) * qt_Opacity;
}
