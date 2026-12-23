#version 440
// Every app on the same rounded tile, like a phone's home screen. Icons drawn as a tile already (the theme's, ours) stay
// as they are; full-bleed squares are cut to the tile; anything with its own outline is set on a light tile.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float px; float mode; float keep; vec4 tint; };      // px: one pixel, in 0…1; mode 0 as they are, 1 dark, 2 clear, 3 tinted; keep: mode 0 leaves the shape alone
layout(binding = 1) uniform sampler2D icon;
const float H = 0.4375, R = 0.203;                 // the tile of the icon theme: 224 of 256, corners 52
float a(float x, float y) { return texture(icon, vec2(x, y)).a; }
float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
// The other looks of macOS 26. The plate is what is found along the tile's edge, the drawing is what differs from it.
vec4 look(vec4 col, vec4 top, vec4 bot, vec2 uv, float d) {
    if (mode < 0.5) return col;
    vec3 c = col.a > 0.0 ? col.rgb / col.a : vec3(0.0), plate = mix(top.rgb / max(top.a, 0.01), bot.rgb / max(bot.a, 0.01), smoothstep(0.15, 0.85, uv.y));
    float diff = length(c - plate), g = smoothstep(0.10, 0.46, diff), l = lum(c);
    float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
    vec3 night = mix(vec3(0.20, 0.20, 0.215), vec3(0.085, 0.085, 0.095), uv.y);
    float rim = smoothstep(-2.6 * px, -0.8 * px, d) * (0.45 + 0.55 * abs(uv.x + uv.y - 1.0));
    if (mode < 1.5) {
        // dark: light plates turn to night and their drawing keeps its colour; coloured plates give their colour to the drawing
        float psat = max(plate.r, max(plate.g, plate.b)) - min(plate.r, min(plate.g, plate.b)), pl = lum(plate);
        float pale = smoothstep(0.55, 0.8, pl) * (1.0 - smoothstep(0.12, 0.3, psat));
        vec3 ink = l < 0.35 && sat < 0.25 ? vec3(0.92) - c : c;
        vec3 vivid = clamp(plate / max(max(plate.r, max(plate.g, plate.b)), 0.01), 0.0, 1.0);
        vec3 onDark = mix(c, mix(vivid, vec3(1.0), 0.12) * (0.55 + 0.45 * l), smoothstep(0.5, 0.9, l) * (1.0 - smoothstep(0.1, 0.3, sat)) * smoothstep(0.2, 0.4, psat));
        onDark = mix(onDark, vivid, (1.0 - smoothstep(0.15, 0.4, l)) * smoothstep(0.2, 0.4, psat));     // dark drawing on a coloured plate
        vec3 o = mix(night, mix(onDark, ink, pale), g);
        return vec4(o + rim * 0.16, 1.0) * col.a;
    }
    float body = g * (0.62 + 0.38 * smoothstep(0.0, 0.55, diff));
    if (mode < 2.5) {
        // clear: a pane of glass with the drawing etched in white
        float a_ = 0.15 + 0.10 * (1.0 - uv.y);
        float w = clamp(a_ + body * 0.80 + rim * 0.42, 0.0, 0.97);
        return vec4(vec3(1.0), 1.0) * w * col.a;
    }
    vec3 t = mix(tint.rgb, vec3(1.0), 0.14 * body);
    vec3 o = mix(mix(night, tint.rgb * 0.34, 0.45), t, body);
    return vec4(o + rim * 0.14, 1.0) * col.a;
}
void main() {
    vec2 uv = qt_TexCoord0;
    if (keep > 0.5 && mode < 0.5) { fragColor = texture(icon, uv) * qt_Opacity; return; }
    float lo = 0.105, hi = 0.895, in1 = 0.15, in2 = 0.85;
    // on the tile's edges and close to its corners
    float s = min(min(min(a(0.5, lo), a(0.5, hi)), min(a(lo, 0.5), a(hi, 0.5))), min(min(a(0.3, lo), a(0.7, lo)), min(a(0.3, hi), a(0.7, hi))));
    s = min(s, min(min(a(in1, in1), a(in2, in1)), min(a(in1, in2), a(in2, in2))));
    float full = min(min(a(0.02, 0.02), a(0.98, 0.02)), min(a(0.02, 0.98), a(0.98, 0.98)));
    // a square with sharp corners, whatever its margin
    float sharp = min(min(a(0.09, 0.09), a(0.91, 0.09)), min(a(0.09, 0.91), a(0.91, 0.91)));
    vec2 q = abs(uv - 0.5) - H + R;
    // a squircle rather than a circle in the corners
    vec2 c = max(q, 0.0);
    float d = pow(pow(c.x, 2.4) + pow(c.y, 2.4), 1.0 / 2.4) + min(max(q.x, q.y), 0.0) - R;
    vec4 top = (texture(icon, vec2(0.24, 0.12)) + texture(icon, vec2(0.76, 0.12))) * 0.5, bot = (texture(icon, vec2(0.24, 0.88)) + texture(icon, vec2(0.76, 0.88))) * 0.5;
    if (s > 0.8 && full < 0.8 && sharp < 0.5) { fragColor = look(texture(icon, uv), top, bot, uv, d) * qt_Opacity; return; }
    float m = clamp(0.5 - d / px, 0.0, 1.0);
    vec4 col;
    if (full > 0.8) col = texture(icon, (uv - 0.5) / (2.0 * H) + 0.5);
    else if (s > 0.8) col = texture(icon, uv);
    else {
        vec3 plate = mix(vec3(1.0), vec3(0.875, 0.895, 0.93), smoothstep(0.06, 0.94, uv.y));
        vec2 iu = (uv - 0.5) / 0.66 + 0.5;
        vec4 t = iu.x < 0.0 || iu.y < 0.0 || iu.x > 1.0 || iu.y > 1.0 ? vec4(0.0) : texture(icon, iu);
        col = vec4(plate * (1.0 - t.a) + t.rgb, 1.0);
        // a thin light rim, brighter at the top
        float rim = smoothstep(-2.2 * px, -0.6 * px, d);
        if (mode < 0.5) col.rgb = mix(col.rgb, vec3(1.0), rim * (0.75 - 0.5 * uv.y));
        top = vec4(1.0); bot = vec4(0.875, 0.895, 0.93, 1.0);
    }
    col = look(col, top, bot, uv, d);
    fragColor = col * m * qt_Opacity;
}
