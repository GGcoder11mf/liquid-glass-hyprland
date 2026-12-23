#version 440
// Every app on the same rounded tile, like a phone's home screen. Icons drawn as a tile already (the theme's, ours) stay
// as they are; full-bleed squares are cut to the tile; anything with its own outline is set on a light tile.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float px; };      // px: one pixel, in 0…1
layout(binding = 1) uniform sampler2D icon;
const float H = 0.4375, R = 0.203;                 // the tile of the icon theme: 224 of 256, corners 52
float a(float x, float y) { return texture(icon, vec2(x, y)).a; }
void main() {
    vec2 uv = qt_TexCoord0;
    float lo = 0.105, hi = 0.895, in1 = 0.15, in2 = 0.85;
    // on the tile's edges and close to its corners
    float s = min(min(min(a(0.5, lo), a(0.5, hi)), min(a(lo, 0.5), a(hi, 0.5))), min(min(a(0.3, lo), a(0.7, lo)), min(a(0.3, hi), a(0.7, hi))));
    s = min(s, min(min(a(in1, in1), a(in2, in1)), min(a(in1, in2), a(in2, in2))));
    float full = min(min(a(0.02, 0.02), a(0.98, 0.02)), min(a(0.02, 0.98), a(0.98, 0.98)));
    // a square with sharp corners, whatever its margin
    float sharp = min(min(a(0.09, 0.09), a(0.91, 0.09)), min(a(0.09, 0.91), a(0.91, 0.91)));
    if (s > 0.8 && full < 0.8 && sharp < 0.5) { fragColor = texture(icon, uv) * qt_Opacity; return; }
    vec2 q = abs(uv - 0.5) - H + R;
    // a squircle rather than a circle in the corners
    vec2 c = max(q, 0.0);
    float d = pow(pow(c.x, 2.4) + pow(c.y, 2.4), 1.0 / 2.4) + min(max(q.x, q.y), 0.0) - R;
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
        col.rgb = mix(col.rgb, vec3(1.0), rim * (0.75 - 0.5 * uv.y));
    }
    fragColor = col * m * qt_Opacity;
}
