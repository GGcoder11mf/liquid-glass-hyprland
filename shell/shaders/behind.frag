#version 440
// What lies behind the glass clock: the wallpaper with everything that stands in front of the clock cut out.
// Premultiplied, so the holes can be filled from the surroundings through the mip levels (glyphglass.frag).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 res; };
layout(binding = 1) uniform sampler2D back;
layout(binding = 2) uniform sampler2D front;     // its alpha = how much is covered
void main() {
    vec2 uv = qt_TexCoord0, px = 1.0 / res;
    float m = texture(front, uv).a;
    // a little wider than the cut-out: its soft outline still carries the colour of what is in front
    for (int i = 0; i < 12; i++) {
        float t = float(i) * 0.5236;
        m = max(m, texture(front, uv + vec2(cos(t), sin(t)) * px * (2.0 + 4.0 * fract(float(i) * 0.5))).a);
    }
    float keep = 1.0 - smoothstep(0.02, 0.25, m);
    fragColor = vec4(texture(back, uv).rgb * keep, keep);
}
