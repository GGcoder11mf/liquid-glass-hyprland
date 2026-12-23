#version 440
// Liquid glass material.
// The frosted backdrop itself is Hyprland's layer blur (it follows this item's alpha);
// this shader paints everything that sits *on* the glass:
//   · a translucent tint
//   · a crisp specular rim lit from the top-left, with a softer bounce on the bottom-right
//   · a "lensing" band just inside the edge (the refraction highlight of real glass)
//   · a faint vertical sheen and, in light mode, a hairline for definition
// Shape is a continuous-curvature (superellipse) rounded rectangle with 1 px analytic AA.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;        // item size, px
    float radius;     // corner radius, px
    float smoothing;  // corner exponent: 2 = circular, ~2.6 = Apple-like continuous corner
    vec4 tint;        // straight (non-premultiplied) rgba
    float rim;        // rim + lens strength, 0..1
    float sheen;      // top sheen strength, 0..1
    float bevel;      // lens band width, px
    float outline;    // dark hairline strength (light mode), 0..1
    float pad;        // the item is this much larger than the glass on every side (room for the shadow)
    float shadowAlpha;// peak shadow opacity; keep < Hyprland's ignore_alpha so the shadow isn't blurred
    float shadowBlur; // px
    float shadowY;    // px, downward offset
    vec4 swell;       // top edge swell: centre x, half width, height (px); w unused. The item is swell.z taller.
};

float sdShape(vec2 p, vec2 b, float r, float n) {
    vec2 q = abs(p) - b + r;
    if (q.x > 0.0 && q.y > 0.0)
        return pow(pow(q.x, n) + pow(q.y, n), 1.0 / n) - r;
    return max(q.x, q.y) - r;
}

vec2 shapeNormal(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + r;
    vec2 n = (q.x > 0.0 && q.y > 0.0) ? normalize(q) : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
    return n * vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
}

void main() {
    vec2 full = size + 2.0 * pad;
    vec2 b = size * 0.5;
    vec2 p = (qt_TexCoord0 - 0.5) * full;
    if (swell.w > 0.5) {                             // same outline as the compositor lens (acrylicfinish.frag)
        vec2 q = qt_TexCoord0 * vec2(size.x, size.y + swell.w);
        p = vec2(q.x - b.x, q.y - swell.w - b.y);
        float e = abs(q.x - swell.x) / max(swell.y, 1.0);
        float h = e < 1.0 ? swell.z * 0.5 * (cos(3.14159265 * e) + 1.0) : 0.0;
        float k = clamp((b.y - p.y) / (size.y + h), 0.0, 1.0);
        p.y += h * k * k * (3.0 - 2.0 * k);
    }
    vec2 uv = (p + b) / size;                        // 0..1 across the glass itself
    float r = min(radius, min(b.x, b.y));
    float d = sdShape(p, b, r, smoothing);
    float cov = clamp(0.5 - d, 0.0, 1.0);

    // soft drop shadow, outside the glass only (never darkens the glass itself)
    vec4 shadow = vec4(0.0);
    if (shadowAlpha > 0.0) {
        float ds = sdShape(p - vec2(0.0, shadowY), b, r, smoothing);
        float k = 1.0 - smoothstep(-shadowBlur * 0.35, shadowBlur, ds);
        shadow = vec4(0.0, 0.0, 0.0, shadowAlpha * k * k);
    }
    if (cov <= 0.0) { fragColor = shadow * qt_Opacity; return; }

    float inner = max(-d, 0.0);                      // px from the edge, inside
    vec2 n = shapeNormal(p, b, r);
    float facing = dot(n, normalize(vec2(-0.5, -0.866)));
    float spec = pow(abs(facing), 2.4) * (facing > 0.0 ? 1.0 : 0.6);

    float rimLine = 1.0 - smoothstep(0.0, 1.35, inner);
    float lens = 1.0 - smoothstep(0.0, bevel, inner);
    lens *= lens;
    float top = 1.0 - smoothstep(0.0, 0.55, uv.y);

    vec4 col = vec4(tint.rgb * tint.a, tint.a);

    // dark hairline right at the edge where the light doesn't hit (definition on bright backdrops)
    float hair = outline * rimLine * (1.0 - spec) * 0.9;
    col.rgb *= 1.0 - hair;
    col.a = col.a + hair * (1.0 - col.a);

    float hl = rim * (rimLine * (0.16 + 0.74 * spec) + lens * (0.025 + 0.16 * spec)) + sheen * top * 0.05;
    col.rgb += vec3(hl);
    col.a = col.a + hl * (1.0 - col.a);

    fragColor = (clamp(col, 0.0, 1.0) * cov + shadow * (1.0 - cov)) * qt_Opacity;
}
