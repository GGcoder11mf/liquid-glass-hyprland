#version 440
// Dynamic Island body: a solid black pill that flows out of, and back into, the top edge of the screen.
// Smooth union of the pill with everything above the edge; `goo` is the width of the liquid neck between them.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec4 box;       // centre x, centre y, half width, half height
    float radius;
    float goo;
    vec4 bubble;    // second activity: centre x, centre y, radius, width of its neck
};
void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 q = abs(p - box.xy) - box.zw + radius;
    float pill = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
    float edge = p.y + 1.5;
    float d = pill;
    if (goo > 0.01) {
        float h = max(goo - abs(pill - edge), 0.0) / goo;
        d = min(pill, edge) - h * h * goo * 0.25;
    }
    if (bubble.z > 0.5) {
        float b = length(p - bubble.xy) - bubble.z;
        float k = max(bubble.w, 0.01), h = max(k - abs(d - b), 0.0) / k;
        d = min(d, b) - h * h * k * 0.25;
    }
    fragColor = vec4(0.0, 0.0, 0.0, clamp(0.5 - d, 0.0, 1.0)) * qt_Opacity;
}
