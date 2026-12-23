#version 440
// In-shell twin of the compositor's Liquid Glass lens (shaders/hypr/acrylicfinish.frag) for the lock screen,
// where the glass refracts the wallpaper drawn by the same surface.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    vec2 size; vec2 pad; float radius; float bezel; float depth; float clarity; float disp; vec4 tint;
};
layout(binding = 1) uniform sampler2D back;      // backdrop: the item's rect grown by `pad` px on every side
float sdf(vec2 p, vec2 b, float r) { vec2 q = max(abs(p) - b + r, 0.0); return pow(pow(q.x, 2.6) + pow(q.y, 2.6), 1.0 / 2.6) + min(max(abs(p.x) - b.x + r, abs(p.y) - b.y + r), 0.0) - r; }
vec2 at(vec2 p) { return (p + pad) / (size + 2.0 * pad); }
void main() {
    vec2 p = qt_TexCoord0 * size, c = p - size * 0.5, b = size * 0.5;
    float d = sdf(c, b, radius), a = 1.0 - smoothstep(-0.7, 0.7, d);
    if (a <= 0.0) { fragColor = vec4(0.0); return; }
    vec2 n = vec2(sdf(c + vec2(0.5, 0), b, radius) - sdf(c - vec2(0.5, 0), b, radius), sdf(c + vec2(0, 0.5), b, radius) - sdf(c - vec2(0, 0.5), b, radius));
    n = length(n) > 1e-4 ? normalize(n) : vec2(0.0);
    float bz = min(bezel, min(b.x, b.y) * 0.9), t = clamp(-d / bz, 0.0, 1.0), u = 1.0 - t;
    float slope = min(pow(u, 1.6) * pow(max(1.0 - pow(u, 2.6), 1e-4), 1.0 / 2.6 - 1.0), 10.0);
    vec3 T = refract(vec3(0, 0, -1), normalize(vec3(n * slope, 1.0)), 1.0 / 1.5);
    vec2 sh = -n * depth * length(T.xy) / max(-T.z, 0.25);
    vec3 col = vec3(texture(back, at(p + sh * (1.0 + disp))).r, texture(back, at(p + sh)).g, texture(back, at(p + sh * (1.0 - disp))).b);
    float cl = mix(1.0, clarity, smoothstep(0.15, 0.85, t));
    if (cl < 0.99) {
        vec3 f = vec3(0.0);
        for (int i = 0; i < 20; i++) { float k = float(i) * 2.399963; f += texture(back, at(p + sh + vec2(cos(k), sin(k)) * sqrt(float(i) + 0.5) * 3.6)).rgb; }
        col = mix(f / 20.0, col, cl);
    }
    col = mix(col, tint.rgb, tint.a * smoothstep(0.0, 0.6, t));
    // one lamp, top-left; a faint glint where it leaves; a one-pixel dark outline (see acrylicfinish.frag)
    float f = dot(n, vec2(-0.6, -0.8)), along = dot(c / b, vec2(-0.6, -0.8)) / 1.4, e = -d;
    float key = smoothstep(-0.05, 1.0, along) * smoothstep(0.0, 0.5, f), glint = smoothstep(0.30, 1.0, -along) * smoothstep(0.0, 0.5, -f);
    float in1 = smoothstep(0.7, 1.5, e);
    col += in1 * (1.0 - smoothstep(1.7, 2.7, e)) * (0.035 + 0.62 * key + 0.20 * glint) + in1 * (1.0 - smoothstep(1.5, bz * 0.30, e)) * 0.035 * key;
    col *= 1.0 - (1.0 - in1) * 0.5;
    fragColor = vec4(min(col, 1.0) * a, a) * qt_Opacity;
}
