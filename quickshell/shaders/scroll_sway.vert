#version 440
// The clipboard's scroll swaying on its cord (modules/clipboard/
// ClipboardScroll.qml). It hangs from a pin at (pinX, pinY) and swings as a
// strip of constant curvature: `headAngle` (radians, to the right) at the
// pin, `footAngle` at `hangs` px below it, so the foot trails the head as
// a hanging cloth's does while it stays the same length.

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;

layout(location = 0) out vec2 qt_TexCoord0;
layout(location = 1) out float vTurn;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pinX;
    float pinY;
    float headAngle;
    float footAngle;
    float hangs;
} ubuf;

void main() {
    float s = qt_Vertex.y - ubuf.pinY;
    float a0 = ubuf.headAngle;
    float k = (ubuf.footAngle - ubuf.headAngle) / max(1.0, ubuf.hangs);
    float a = a0 + k * s;
    vec2 line;
    if (abs(k) < 1e-7)
        line = vec2(sin(a0), cos(a0)) * s;
    else
        line = vec2((cos(a0) - cos(a)) / k, (sin(a) - sin(a0)) / k);
    vec2 p = vec2(ubuf.pinX, ubuf.pinY) + line + (qt_Vertex.x - ubuf.pinX) * vec2(cos(a), -sin(a));

    qt_TexCoord0 = qt_MultiTexCoord0;
    vTurn = a;
    gl_Position = ubuf.qt_Matrix * vec4(p, 0.0, 1.0);
}
