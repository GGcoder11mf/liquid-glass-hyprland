#version 440
// One window button: coloured glass (as in macOS 27) with an exactly centred symbol. Same maths as plugins/hyprbars (lights.hpp).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float box;        // side of the item, px
    float size;       // diameter now, px (12 at rest)
    float kind;       // 0 none, 1 close, 2 minimise, 3 zoom
    float ink;        // 0…1 symbol visibility
    float glass;      // 0 flat … 1 glass
    vec2 off;         // leaning, px
    vec4 tone;
};
float seg(vec2 p, vec2 a, vec2 b, float r) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - r; }
float tri(vec2 q) { return max(max(q.x - 3.05, -3.05 - q.y), (1.35 - (q.x - q.y)) * 0.7071); }
float glyph(vec2 p) {
    if (kind < 0.5) return 99.0;
    if (kind < 1.5) return min(seg(p, vec2(-2.15), vec2(2.15), 0.62), seg(p, vec2(2.15, -2.15), vec2(-2.15, 2.15), 0.62));
    if (kind < 2.5) return seg(p, vec2(-2.75, 0.0), vec2(2.75, 0.0), 0.68);
    return min(tri(p), tri(-p));
}
void main() {
    float u = 12.0 / size, aa = u * 0.5;
    vec2 p = (qt_TexCoord0 * box - box * 0.5 - off) * u;
    float r = length(p), d = r - 6.0;
    float side = abs(p.x) / max(r, 0.1), down = max(p.y / max(r, 0.1), 0.0);
    float rim = glass * smoothstep(1.9, 0.2, -d) * (0.52 + 0.26 * side - 0.34 * down);
    vec3 c = tone.rgb;
    c = mix(c, vec3(1.0), glass * 0.26 * smoothstep(-1.5, 5.5, p.y));
    c = mix(c, c * c * 0.62, rim);
    c *= 1.0 - 0.62 * ink * smoothstep(aa, -aa, glyph(p));
    float body = smoothstep(aa, -aa, d);
    float glow = glass * 0.26 * (1.0 - smoothstep(-0.6, 2.4, length(p - vec2(0.0, 1.4)) - 6.0)) * (1.0 - body);
    fragColor = vec4(c * body + tone.rgb * glow, body + glow) * qt_Opacity;
}
