#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 surfaceSize;
    float lensPosition;
} ubuf;
layout(binding = 1) uniform sampler2D source;

// Qt Quick textures use premultiplied alpha. Composite a reflection
// without flattening the original glass onto an opaque background.
vec4 over(vec4 dst, vec3 rgb, float a) {
    a = clamp(a, 0.0, 1.0);
    return vec4(rgb * a, a) + dst * (1.0 - a);
}

void main() {
    vec2 sizePx = max(ubuf.surfaceSize, vec2(1.0));
    vec2 point = qt_TexCoord0 * sizePx;
    float radius = min(sizePx.y * 0.46, 10.2);
    vec2 center = vec2(clamp(ubuf.lensPosition * sizePx.x,
                            radius + 7.0, sizePx.x - radius - 7.0),
                       sizePx.y * 0.50);
    vec2 offset = point - center;
    vec2 d = offset / radius;
    float r = length(d);
    vec4 original = texture(source, qt_TexCoord0);

    // Outside the water bead the original pixels (and alpha) are unaltered.
    if (r >= 1.0) {
        fragColor = original * ubuf.qt_Opacity;
        return;
    }

    // Continuous radial mapping: roughly 1.15x enlargement in the clear
    // centre, smoothly returning to the original at the outer boundary.
    // One texture lookup, with no blur kernel or duplicated lettering.
    float compression = 1.0 - 0.13 * (1.0 - smoothstep(0.20, 1.0, r));
    vec4 glass = texture(source, (center + offset * compression) / sizePx);

    // A darker contact edge and opposed bright specular crescents suggest
    // the curvature of water. Keep the centre almost completely clear.
    float fade = 1.0 - smoothstep(0.94, 1.0, r);
    vec2 unitDir = d / max(r, 0.001);
    float lightSide = 0.5 - 0.5 * dot(unitDir, normalize(vec2(0.55, 1.0)));
    float innerDistance = (r - 0.82) / 0.09;
    float rimDistance = (r - 0.93) / 0.055;
    float innerEdge = exp(-innerDistance * innerDistance);
    float rim = exp(-rimDistance * rimDistance);

    glass = over(glass, vec3(0.045, 0.095, 0.085),
                 innerEdge * (0.11 + 0.25 * (1.0 - lightSide)) * fade);
    glass = over(glass, vec3(0.94, 0.98, 0.96),
                 rim * (0.18 + 0.56 * (lightSide * lightSide)) * fade);

    // Narrow lower caustic, plus a tiny rounded sky reflection above.
    vec2 lower = (d - vec2(0.21, 0.72)) / vec2(0.31, 0.12);
    float caustic = exp(-dot(lower, lower) * 1.65);
    glass = over(glass, vec3(0.91, 0.99, 0.96), 0.37 * caustic * fade);
    vec2 upper = (d - vec2(-0.39, -0.66)) / vec2(0.22, 0.12);
    float shine = exp(-dot(upper, upper) * 1.5);
    glass = over(glass, vec3(1.0, 1.0, 1.0), 0.64 * shine * fade);

    fragColor = glass * ubuf.qt_Opacity;
}
