#version 440
// Small alpha tricks for clock faces. mode 0: a minus b (outlines) · 1: a thresholded (blurred blobs melt together) · 2: a cut into slats · 3: a below a wave
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 res; float mode; float n; float cut; };
layout(binding = 1) uniform sampler2D a;
layout(binding = 2) uniform sampler2D b;
void main() {
    vec4 c = texture(a, qt_TexCoord0);
    if (mode < 0.5) c *= 1.0 - texture(b, qt_TexCoord0).a;
    else if (mode < 1.5) { float w = max(fwidth(c.a), 0.002); float k = smoothstep(cut - w, cut + w, c.a); c = c.a > 0.001 ? c / c.a * k : vec4(0.0); }
    else if (mode > 2.5) {                                              // 3: only below a wavy water line
        float y = cut + 0.018 * sin(qt_TexCoord0.x * n * 6.2832) , w = fwidth(qt_TexCoord0.y);
        c *= smoothstep(y - w, y + w, qt_TexCoord0.y);
    } else {
        float y = qt_TexCoord0.y * n, w = fwidth(y), f = fract(y);
        float open = mix(0.92, cut, qt_TexCoord0.y);                    // slats get thinner towards the bottom
        c *= smoothstep(0.0, w, f) * (1.0 - smoothstep(open - w, open, f));
    }
    fragColor = c * qt_Opacity;
}
