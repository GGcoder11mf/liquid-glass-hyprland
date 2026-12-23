#version 440
layout(location = 0) in vec2 uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec4 wrect; vec4 srect; float t; };
layout(binding = 1) uniform sampler2D src;
void main() {
    vec4 c = texture(src, uv);
    // the window's own round corners
    vec2 p = uv * wrect.zw, q = min(p, wrect.zw - p); float r = 12.0;
    float d = q.x < r && q.y < r ? length(vec2(r) - q) - r : -1.0;
    fragColor = c * (1.0 - smoothstep(-0.7, 0.7, d)) * qt_Opacity;
}
