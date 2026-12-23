#version 440
// The genie: the window's sides bend into a funnel that ends at its place in the Dock, then it slides down through it.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec4 wrect; vec4 srect; float t; };
float ease(float x) { x = clamp(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }
void main() {
    uv = qt_MultiTexCoord0;
    float bend = ease(t / 0.42), slide = clamp((t - 0.22) / 0.78, 0.0, 1.0);
    slide = slide * slide * (2.2 - 1.2 * slide);
    float top = wrect.y, end = srect.y, span = max(1.0, end - top);
    float y = min(end, top + uv.y * wrect.w * mix(1.0, 0.82, bend * 0.4) + slide * span);
    // half way down, the window is still nearly as wide as it was; close to the Dock it is as narrow as its icon
    float k = ease((y - top) / span) * bend;
    float left = mix(wrect.x, srect.x, k), right = mix(wrect.x + wrect.z, srect.x + srect.z, k);
    gl_Position = qt_Matrix * vec4(mix(left, right, uv.x), y, 0.0, 1.0);
}
