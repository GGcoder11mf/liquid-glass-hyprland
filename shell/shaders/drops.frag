#version 440
// Screen saver "Liquid Drops": drops of clear glass that drift over the wallpaper, meet, and flow into one another.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 size; float t; };
layout(binding = 1) uniform sampler2D back;
const int N = 9;
vec3 drop(int i) {
    float k = float(i), s = t * (0.045 + 0.008 * fract(k * 0.618)), asp = size.x / size.y;
    vec2 p = vec2(0.46 * asp * sin(s * 1.3 + k * 2.4) + 0.10 * asp * sin(s * 3.1 + k * 5.1), 0.38 * sin(s * 1.7 + k * 4.1) + 0.09 * cos(s * 2.9 + k));
    return vec3(p, 0.055 + 0.075 * fract(k * 0.7548 + 0.31) + 0.008 * sin(s * 5.0 + k * 3.0));
}
vec3 field(vec2 p) {                                   // value and gradient
    float f = 0.0; vec2 g = vec2(0.0);
    for (int i = 0; i < N; i++) { vec3 d = drop(i); vec2 q = p - d.xy; float r2 = max(dot(q, q), 1e-5), a = d.z * d.z / r2; a *= a; f += a; g += -4.0 * a * q / r2; }
    return vec3(f, g);
}
void main() {
    vec2 uv = qt_TexCoord0; float asp = size.x / size.y; vec2 p = (uv - 0.5) * vec2(asp, 1.0);
    vec3 f = field(p); float gl = max(length(f.yz), 1e-4), px = 1.0 / size.y;
    float d = (f.x - 1.0) / gl;                        // about the distance to the edge, inside positive
    vec3 sh = field(p - vec2(0.0, 0.012)), bg = texture(back, uv).rgb;
    bg *= 1.0 - 0.30 * smoothstep(-0.9, 0.0, (sh.x - 1.0) / max(length(sh.yz), 1e-4) / 0.030) * (1.0 - smoothstep(-px, px, d));
    float a = smoothstep(-0.8 * px, 0.8 * px, d);
    if (a <= 0.0) { fragColor = vec4(bg, 1.0) * qt_Opacity; return; }
    // a dome: thick in the middle, falling steeply at the edge
    float h = 1.0 - pow(1.0 / max(f.x, 1.0), 0.5), u = 1.0 - clamp(h * 1.15, 0.0, 1.0);
    vec2 n = -f.yz / gl;
    float slope = min(1.5 * pow(u, 1.5) / sqrt(max(1.0 - pow(u, 2.4), 0.02)), 7.0);
    vec3 T = refract(vec3(0, 0, -1), normalize(vec3(n * slope, 1.0)), 1.0 / 1.45);
    vec2 s = T.xy / max(-T.z, 0.3) * 0.16; s.x /= asp;
    vec3 col = vec3(texture(back, uv + s * 1.05).r, texture(back, uv + s).g, texture(back, uv + s * 0.95).b);
    float edge = 1.0 - smoothstep(1.4, 2.6, f.x);         // the distance is only right near the edge
    float rim = edge * smoothstep(0.0, 1.2 * px, d) * (1.0 - smoothstep(1.6 * px, 3.4 * px, d));
    float lit = pow(max(dot(n, normalize(vec2(-0.75, -0.66))), 0.0), 2.0) * 0.62 + pow(max(dot(n, normalize(vec2(0.75, 0.66))), 0.0), 2.4) * 0.36 + 0.07;
    col += rim * lit + pow(u, 4.0) * 0.10 * lit;
    col *= 1.0 - 0.28 * edge * (1.0 - smoothstep(0.0, 1.1 * px, d));
    fragColor = vec4(mix(bg, min(col, 1.0), a), 1.0) * qt_Opacity;
}
