#version 440
// Glass controls: switch, slider, segmented control, checkbox, button. One track and one piece of glass on it.
// At rest a knob is solid; while it is held or moving (glass = 1) it is a clear lens that bends and magnifies the track
// under it, as on macOS Tahoe. Buttons are the piece of glass alone. Rim: measured, see shaders/hypr/acrylicfinish.frag.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;        // item, px
    vec4 track;       // x y w h; w = 0: none
    vec4 knob;        // x y w h
    vec4 cOff;        // track colours, straight alpha
    vec4 cOn;
    vec4 knobC;       // colour of the solid knob, or fill of the button
    float fill;       // track is cOn left of this x
    float glass;      // 0 solid ... 1 clear lens
    float rim;        // strength of the bright line while solid
    float knobR;      // corner radius, < 0 = capsule
    float shadow;     // under the knob
    float glow;       // light spreading from the pointer
    vec2 touch;       // where the pointer is
    float edge;       // thin dark line around it (light mode)
};
float sd(vec2 p, vec4 b, float r) {
    vec2 h = b.zw * 0.5, q = abs(p - b.xy - h) - h;
    r = r < 0.0 ? min(h.x, h.y) : min(r, min(h.x, h.y));
    q += r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
vec4 under(vec2 p) {                      // the track, premultiplied
    if (track.z <= 0.0) return vec4(0.0);
    float c = clamp(0.5 - sd(p, track, -1.0), 0.0, 1.0);
    vec4 k = mix(cOff, cOn, clamp(fill - p.x + 0.5, 0.0, 1.0));
    return vec4(k.rgb * k.a, k.a) * c;
}
vec4 over(vec4 a, vec4 b) { return a + b * (1.0 - a.a); }
void main() {
    vec2 p = qt_TexCoord0 * size;
    vec4 col = under(p);
    if (knob.z > 0.0) {
        float d = sd(p, knob, knobR), cov = clamp(0.5 - d, 0.0, 1.0);
        if (shadow > 0.0 && cov < 1.0) {
            float s = 1.0 - smoothstep(-1.0, 6.0, sd(p - vec2(0.0, 1.2), knob, knobR));
            col = over(vec4(0.0, 0.0, 0.0, shadow * s * s), col);
        }
        if (cov > 0.0) {
            vec2 n = vec2(sd(p + vec2(0.5, 0.0), knob, knobR) - sd(p - vec2(0.5, 0.0), knob, knobR), sd(p + vec2(0.0, 0.5), knob, knobR) - sd(p - vec2(0.0, 0.5), knob, knobR));
            n = length(n) > 1e-4 ? normalize(n) : vec2(0.0);
            float half_ = min(knob.z, knob.w) * 0.5, e = max(-d, 0.0), bz = max(half_ * 0.85, 2.0), t = clamp(e / bz, 0.0, 1.0), u = 1.0 - t;
            vec4 body = vec4(knobC.rgb * knobC.a, knobC.a);
            if (glass > 0.0) {
                // taller than its track (the switch): the drop shows the whole track smaller, with its edges in view, and the
                // steep rim folds its colour round the outside. Otherwise it magnifies a little.
                float whole = step(12.0, track.w) * smoothstep(1.08, 1.28, knob.w / max(track.w, 1.0));
                float slope = min(pow(u, 1.6) * pow(max(1.0 - pow(u, 2.6), 1e-4), 1.0 / 2.6 - 1.0), 10.0);
                vec3 T = refract(vec3(0.0, 0.0, -1.0), normalize(vec3(n * slope, 1.0)), 1.0 / 1.5);
                float bend = bz * 1.5 * length(T.xy) / max(-T.z, 0.25);
                float rimward = 1.0 - smoothstep(0.6, 4.6, e);
                vec2 c = knob.xy + knob.zw * 0.5, sh = -n * mix(bend, rimward * half_ * 1.05, whole);
                // a lens squeezes more towards its edge: straight lines come out curved
                vec2 v = (p - c) / (knob.zw * 0.5);
                float mag = mix(0.90, 1.26 + 0.34 * dot(v, v) * (1.0 - rimward), whole);
                vec2 q = c + (p - c) * mag + sh;
                vec2 dis = mix(sh * 0.10, n * (0.35 + 1.3 * pow(u, 1.5)), whole);
                vec4 r = under(q + dis), g = under(q), b = under(q - dis);
                vec4 lens = vec4(r.r, g.g, b.b, mix(max(g.a, max(r.a, b.a)), (r.a + g.a + b.a) / 3.0, whole));   // split colours add light, never a dark seam
                lens = over(vec4(vec3(0.10), 0.10) * (1.0 - 0.3 * whole), lens);
                body = mix(body, lens, glass);
            }
            float in1 = smoothstep(0.0, 0.8, e), line = in1 * (1.0 - smoothstep(1.1, 2.1, e));
            float lobes = 0.08 + 0.19 * pow(max(dot(n, vec2(-0.906, -0.423)), 0.0), 1.5) + 0.16 * pow(max(dot(n, vec2(0.788, 0.616)), 0.0), 1.5);
            float k = mix(rim, 1.7, glass);
            float add = k * (line * lobes + in1 * pow(1.0 - clamp(e / 6.0, 0.0, 1.0), 1.5) * 0.055);
            add += glow * 0.20 * exp(-dot(p - touch, p - touch) / (2.0 * 26.0 * 26.0));
            body = vec4(min(body.rgb + add, 1.0), min(body.a + add * (1.0 - body.a), 1.0));
            float dk = (1.0 - in1) * mix(edge, max(edge, 0.25), glass);
            body = vec4(body.rgb * (1.0 - dk), body.a + dk * (1.0 - body.a));
            col = mix(col, body, cov);
        }
    }
    fragColor = min(col, 1.0) * qt_Opacity;
}
