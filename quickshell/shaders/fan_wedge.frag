#version 440
// One blade of the wallpaper picker's fan (modules/wallpaper/FanWedge.qml):
// a wedge between two rays from the hub on the right of the screen, the
// wallpaper seen through it at full-screen size (cut to cover the screen,
// as the desktop would show it), so the blades are slits onto whole
// wallpapers. A hairline of light runs along the upper edge (both edges
// for the blade in front), and the blade darkens a little towards its
// edges for depth.
//
// Angles are measured from the leftward direction, positive downwards
// (screen y), in radians. A point at angle psi and distance r from the hub
// is r * sin(a - psi) pixels from the ray at angle a (signed), which gives
// one-pixel smooth edges at any size.
//
// Compile: /usr/lib/qt6/bin/qsb --qt6 -o fan_wedge.frag.qsb fan_wedge.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // The part of the texture shown on the whole screen: x, y, w, h (0..1).
    vec4 crop;
    // The item's size, its place on the screen and the screen's size (px).
    vec2 pixels;
    vec2 offset;
    vec2 screen;
    // The hub, in the item's pixels.
    vec2 hub;
    // The blade's upper and lower rays.
    float a0;
    float a1;
    // The picture's share (0 shows `fill` alone, while it loads), and how
    // solid the blade is (the one in front, at rest, gives way to the
    // preview under it, which is the same picture, sharper or moving).
    float picture;
    float solid;
    vec4 fill;
    // Darkening of the blade (0..1) and of its edges.
    float dim;
    float shade;
    // The light along the upper edge, along the lower edge (0..1 each),
    // its colour and width in pixels.
    float edge0;
    float edge1;
    vec4 lineColor;
    float lineWidth;
};

layout(binding = 1) uniform sampler2D source;

void main()
{
    vec2 p = qt_TexCoord0 * pixels;
    vec2 v = p - hub;
    float r = length(v);

    // Signed distances to the two rays (inside: s0 < 0 < s1).
    float s0 = -cos(a0) * v.y - sin(a0) * v.x;
    float s1 = -cos(a1) * v.y - sin(a1) * v.x;
    // The side of the hub the blade opens to (not its mirror image).
    float am = 0.5 * (a0 + a1);
    float ahead = step(0.0, -cos(am) * v.x + sin(am) * v.y);

    float inside = clamp(0.5 - s0, 0.0, 1.0) * clamp(0.5 + s1, 0.0, 1.0) * ahead;

    vec2 uv = crop.xy + ((offset + p) / screen) * crop.zw;
    vec3 c = mix(fill.rgb, texture(source, uv).rgb, picture);

    // Depth: darker towards the edges, more so the narrower the blade.
    float toEdge = min(-s0, s1);
    c *= 1.0 - shade * (1.0 - smoothstep(0.0, 46.0, toEdge));
    c *= 1.0 - dim;

    // Light along the edges (from just off the hub outwards).
    float w = max(0.5, lineWidth);
    float l0 = edge0 * clamp(1.0 - abs(s0) / w, 0.0, 1.0);
    float l1 = edge1 * clamp(1.0 - abs(s1) / w, 0.0, 1.0);
    float line = max(l0, l1) * ahead * smoothstep(8.0, 40.0, r) * lineColor.a;

    float body = inside * solid;
    vec4 col = vec4(c * body, body);
    col = col * (1.0 - line) + vec4(lineColor.rgb * line, line);
    fragColor = col * qt_Opacity;
}
