#version 440
// Four 8 px cells that tell the compositor where the glass of this very picture is (plugins/liquidglass ":px").
// Each cell: value * 8 in red (high byte) and green (low byte). Blue: 0 how much glass (0…1), 1 a check mark,
// 2 how many separate pieces follow this one (102 = none, it is a single pane), 3 the corner radius of a piece, px (255 = capsule).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float amount;
    vec4 lens;
    float b2;
    float b3;
};
void main() {
    int i = int(clamp(qt_TexCoord0.x * 4.0, 0.0, 3.0));
    float v = floor(clamp(lens[i], 0.0, 8191.0) * 8.0 + 0.5);
    float hi = floor(v / 256.0);
    fragColor = vec4(hi / 255.0, (v - hi * 256.0) / 255.0, i == 0 ? amount : (i == 1 ? 102.0 : i == 2 ? b2 : b3) / 255.0, 1.0);
}
