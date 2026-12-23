#version 440
// A list with one selected row, drawn as a whole. At rest the selection is a tinted piece of glass under its row. On its
// way to another row it is a clear drop that bends the symbols and words it passes over.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;        // list, px
    vec4 pill;        // x y w h; h = 0: nothing selected
    vec4 tint;        // straight alpha
    float held;       // 0 resting ... 1 clear drop
    float corner;
    float edge;       // thin dark line around it
};
layout(binding = 1) uniform sampler2D source;
vec4 b;
float r;
float sd(vec2 p) { vec2 h = b.zw * 0.5, q = abs(p - b.xy - h) - h + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
vec4 tex(vec2 p) { return texture(source, clamp(p / size, 0.0, 1.0)); }
void main() {
    vec2 p = qt_TexCoord0 * size;
    vec4 col = texture(source, qt_TexCoord0);
    if (pill.w > 0.0) {
        b = vec4(pill.x, pill.y - 3.0 * held, pill.z, pill.w + 6.0 * held);
        r = min(mix(corner, 16.0, held), b.w * 0.5);
        float d = sd(p), cov = clamp(0.5 - d, 0.0, 1.0);
        if (cov > 0.0) {
            vec2 n = vec2(sd(p + vec2(0.5, 0.0)) - sd(p - vec2(0.5, 0.0)), sd(p + vec2(0.0, 0.5)) - sd(p - vec2(0.0, 0.5)));
            n = length(n) > 1e-4 ? normalize(n) : vec2(0.0);
            float e = max(-d, 0.0), u = 1.0 - clamp(e / 13.0, 0.0, 1.0);
            // Snell through a rounded edge, like every other lens here
            float slope = min(pow(u, 1.6) * pow(max(1.0 - pow(u, 2.6), 1e-4), 1.0 / 2.6 - 1.0), 10.0);
            vec3 T = refract(vec3(0.0, 0.0, -1.0), normalize(vec3(n * slope, 1.0)), 1.0 / 1.5);
            vec2 sh = -n * 19.0 * length(T.xy) / max(-T.z, 0.25) * held;
            vec2 c = vec2(p.x, b.y + b.w * 0.5);                       // a cylinder: it magnifies up and down
            vec2 q = mix(p, c + (p - c) * 0.86, held) + sh, dis = sh * 0.09;
            vec4 t = held > 0.001 ? vec4(tex(q + dis).r, tex(q).g, tex(q - dis).b, max(tex(q).a, max(tex(q + dis).a, tex(q - dis).a))) : col;
            float a = tint.a * mix(1.0, 0.34, held);
            vec4 body = t + vec4(tint.rgb * a, a) * (1.0 - t.a);
            float in1 = smoothstep(0.0, 0.8, e), line = in1 * (1.0 - smoothstep(1.1, 2.1, e));
            float lobes = 0.08 + 0.19 * pow(max(dot(n, vec2(-0.906, -0.423)), 0.0), 1.5) + 0.16 * pow(max(dot(n, vec2(0.788, 0.616)), 0.0), 1.5);
            float add = mix(1.15, 1.9, held) * (line * lobes + in1 * pow(1.0 - clamp(e / 6.0, 0.0, 1.0), 1.5) * 0.055);
            body = vec4(min(body.rgb + add, 1.0), min(body.a + add * (1.0 - body.a), 1.0));
            float dk = (1.0 - in1) * mix(edge, max(edge, 0.25), held);
            body = vec4(body.rgb * (1.0 - dk), body.a + dk * (1.0 - body.a));
            col = mix(col, body, cov);
        }
    }
    fragColor = min(col, 1.0) * qt_Opacity;
}
