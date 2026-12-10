#version 440
// The Grimoire lock's way in and out (modules/lock/themes/grimoire/
// GrimoireSurface.qml), and the wallpaper's change in the same theme:
// the picture burns away like a page held to a candle, from its edges and
// a few spots inward along a ragged front, the front glowing with the
// witchfire, the paper just ahead of it scorched brown, flakes of it
// lifting off as ash. `progress` 0 is the picture whole, 1 burnt away
// (what's under it shows through). Premultiplied.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    float progress;
    vec4 fireColor;
    vec4 hotColor;
} ubuf;

layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 5; i++) {
        v += a * noise(p);
        p = p * 2.07 + vec2(13.1, 7.7);
        a *= 0.5;
    }
    return v;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 res = vec2(max(ubuf.itemWidth, 1.0), max(ubuf.itemHeight, 1.0));
    float aspect = res.x / res.y;
    vec2 q = vec2(uv.x * aspect, uv.y);

    // When each point catches: the edges first (the bottom soonest, as
    // fire climbs), a few spots in the open, all of it ragged.
    float edge = min(min(uv.x, 1.0 - uv.x) * aspect, min(uv.y * 1.25, (1.0 - uv.y) * 0.7));
    float spots = 1.0 - smoothstep(0.0, 0.32, length((uv - vec2(0.3, 0.62)) * vec2(aspect, 1.0)) - 0.05)
        + 1.0 - smoothstep(0.0, 0.28, length((uv - vec2(0.74, 0.35)) * vec2(aspect, 1.0)) - 0.03);
    float catchAt = clamp(edge * 1.5, 0.0, 1.0) * 0.62 + fbm(q * 3.2) * 0.5 - spots * 0.22;
    catchAt = clamp(catchAt, 0.0, 1.0);

    // The front sweeps from before the first point catches to past the last.
    float t = ubuf.progress * 1.3 - 0.15;
    float d = catchAt - t; // < 0 burnt, 0 the front, > 0 still paper
    float px = 1.0 / res.y;
    float glowW = 0.018;
    float scorchW = 0.075;

    vec4 paper = texture(source, uv);
    // Scorched brown ahead of the front, blackening as it nears.
    float scorch = 1.0 - smoothstep(0.0, scorchW, d);
    vec3 col = paper.rgb;
    col = mix(col, col * vec3(0.55, 0.36, 0.22), scorch * 0.85);
    col = mix(col, vec3(0.04, 0.025, 0.02), smoothstep(scorchW * 0.35, 0.0, d) * 0.9);

    // The front, glowing: white-hot at its heart, witchfire round it.
    float front = 1.0 - smoothstep(0.0, glowW, abs(d));
    float hot = 1.0 - smoothstep(0.0, glowW * 0.35, abs(d + glowW * 0.15));
    col = mix(col, ubuf.fireColor.rgb * 1.25, front * 0.95);
    col = mix(col, ubuf.hotColor.rgb, hot * 0.8);

    // Burnt: gone, but for flakes of ash lifting just behind the front.
    float gone = smoothstep(-px * 1.5, px * 1.5, -d);
    vec2 cell = floor(q * 90.0);
    float flake = step(0.82, hash(cell)) * (1.0 - smoothstep(0.0, 0.05, -d)) * gone;
    float a = (1.0 - gone) + flake * 0.85;
    col = mix(col, mix(vec3(0.16, 0.14, 0.13), ubuf.fireColor.rgb, 0.35 * (1.0 - smoothstep(0.0, 0.02, -d))), flake * gone);

    a = clamp(a, 0.0, 1.0) * paper.a;
    fragColor = vec4(col * a, a) * ubuf.qt_Opacity;
}
