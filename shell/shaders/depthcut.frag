#version 440
// The part of the wallpaper that stands in front of the clock: the wallpaper itself, cut by its depth map
// (red = nearness, green = subject). The cut is a uniform, so it can be moved live.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float cut; float wNear; float wSubject; };
layout(binding = 1) uniform sampler2D pic;
layout(binding = 2) uniform sampler2D map;
void main() {
    vec2 m = texture(map, qt_TexCoord0).rg;
    float a = max(wNear * smoothstep(cut - 0.018, cut + 0.030, m.r), wSubject * smoothstep(0.30, 0.78, m.g));
    fragColor = vec4(texture(pic, qt_TexCoord0).rgb * a, a) * qt_Opacity;
}
