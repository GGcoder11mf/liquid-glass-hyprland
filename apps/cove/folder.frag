#version 440
// A folder in another colour: the drawing's light and dark parts are kept, its blue is replaced.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec4 tone; };
layout(binding = 1) uniform sampler2D src;
void main() {
    vec4 c = texture(src, qt_TexCoord0);
    if (c.a <= 0.0) { fragColor = vec4(0.0); return; }
    vec3 k = c.rgb / c.a;
    float l = dot(k, vec3(0.299, 0.587, 0.114)), sat = max(k.r, max(k.g, k.b)) - min(k.r, min(k.g, k.b));
    float f = l / 0.62;                                                    // 0.62: the middle of the theme's folder
    vec3 t = f < 1.0 ? tone.rgb * mix(0.55, 1.0, f) : mix(tone.rgb, vec3(1.0), clamp((f - 1.0) * 1.3, 0.0, 0.85));
    fragColor = vec4(mix(k, t, smoothstep(0.06, 0.22, sat)) * c.a, c.a) * qt_Opacity;
}
