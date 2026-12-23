#version 300 es
// Night Shift: warm (~3400 K) colour temperature
precision highp float;
in vec2 v_texcoord;
uniform sampler2D tex;
out vec4 fragColor;
void main() {
    vec4 c = texture(tex, v_texcoord);
    fragColor = vec4(c.r, c.g * 0.80, c.b * 0.56, c.a);
}
