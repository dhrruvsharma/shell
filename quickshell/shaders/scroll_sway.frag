#version 440
// The swaying scroll (see scroll_sway.vert): the picture of it, the light
// on it shifting as it turns.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 1) in float vTurn;

layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pinX;
    float pinY;
    float headAngle;
    float footAngle;
    float hangs;
} ubuf;

layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 c = texture(source, qt_TexCoord0);
    fragColor = vec4(c.rgb * (1.0 - clamp(vTurn, -0.2, 0.2) * 1.1), c.a) * ubuf.qt_Opacity;
}
