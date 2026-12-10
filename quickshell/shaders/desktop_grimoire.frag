#version 440
// Over the wallpaper for the Grimoire desktop theme (modules/desktoptheme/
// GrimoireLayer.qml): flakes of ash caught in the air, thick along the top
// and the sides and thinning out towards the middle so the picture stays
// clear; a few embers rising from below, lit in the witchfire; a haze of
// its light and smoke along the foot; and the dark pressing in from the
// corners, unevenly, as far as a candle's light doesn't reach, deepest in
// the bottom corners where the candle and the moon stand. Still: drawn
// once (and again only while `boot` runs, as the ash settles in). The lock
// screen and the power menu reuse it with `drift` running (px the embers
// have risen) and `chrome` 0 (no haze, no dark corners). Premultiplied.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    float boot;        // 0..1 as the theme switches on
    float lineScale;   // screen px per layer px, inverted (previews)
    float drift;       // px risen since the start (the lock's, running)
    float chrome;      // 1 with the haze and the dark, 0 without
    float unit;        // layout scale: the lock's thumbnails draw it small
    vec4 ashColor;
    vec4 fireColor;    // the witchfire
    vec4 smokeColor;
} ubuf;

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
        p = p * 2.03 + vec2(17.3, 9.1);
        a *= 0.5;
    }
    return v;
}

mat2 rot(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

// A flake of ash at p (its own frame, about unit size): a torn scrap,
// curled at one edge.
float flake(vec2 p, float seed) {
    float a = atan(p.y, p.x);
    float r = length(p);
    float edge = 0.62 + 0.22 * sin(a * 3.0 + seed * 6.0) + 0.14 * sin(a * 5.0 + seed * 11.0);
    return r - edge;
}

void main() {
    vec2 res = vec2(ubuf.itemWidth, ubuf.itemHeight);
    vec2 uv = qt_TexCoord0;
    float aspect = res.x / res.y;
    vec2 frag = uv * res;
    float boot = clamp(ubuf.boot, 0.0, 1.0);
    float lw = max(1.0, ubuf.lineScale);
    float unit = max(ubuf.unit, 0.05);

    // ── The dark at the edges ───────────────────────────────────────────────
    // Uneven, as if the candlelight reached further in some places than
    // others; heaviest in the bottom corners.
    vec2 c = uv - 0.5;
    float ragged = (fbm(uv * vec2(aspect, 1.0) * 2.6 + 4.0) - 0.5) * 0.32;
    float dark = smoothstep(0.42, 0.98, length(c * vec2(aspect * 0.72, 1.0)) + ragged) * 0.42;
    vec2 bl = (uv - vec2(0.0, 1.0)) * vec2(aspect, 1.0);
    vec2 br = (uv - vec2(1.0, 1.0)) * vec2(aspect, 1.0);
    float corner = max(1.0 - smoothstep(0.06, 0.52, length(bl * vec2(0.8, 1.5))), 1.0 - smoothstep(0.06, 0.5, length(br * vec2(0.8, 1.5))));
    dark = clamp(dark + corner * 0.36, 0.0, 0.85) * boot * ubuf.chrome;

    // ── Witchfire haze and smoke along the foot ─────────────────────────────
    vec2 q = vec2(uv.x * aspect, uv.y) * 2.0;
    float wisp = fbm(q + vec2(fbm(q * 0.8 + 7.0) * 1.6, -0.0));
    float low = smoothstep(0.7, 1.02, uv.y + (wisp - 0.5) * 0.16);
    float smoke = low * smoothstep(0.38, 0.78, wisp) * 0.2 * smoothstep(0.0, 0.8, boot) * ubuf.chrome;
    float glowFoot = smoothstep(0.86, 1.0, uv.y) * (0.5 + 0.5 * wisp) * 0.1 * boot * ubuf.chrome;

    // ── Ash, caught in the air ──────────────────────────────────────────────
    float edge = max(1.0 - smoothstep(0.0, 0.24, min(uv.x, 1.0 - uv.x)), 1.0 - smoothstep(0.0, 0.32, uv.y));
    vec3 col = vec3(0.0);
    float cover = 0.0;
    for (int li = 0; li < 3; li++) {
        // Near (big, out of focus), mid and far (specks).
        float cell = (li == 0 ? 124.0 : li == 1 ? 66.0 : 38.0) * unit;
        float depth = li == 0 ? 1.4 : li == 1 ? 1.0 : 0.55;
        // Settling in as the theme comes up; drifting while it runs.
        vec2 g = (frag + vec2(12.0, -40.0) * (1.0 - boot) * depth + vec2(0.15, 0.35) * ubuf.drift * depth) / cell;
        vec2 id = floor(g) + float(li) * 37.7;
        float want = mix(li == 0 ? 0.012 : 0.035, li == 0 ? 0.2 : li == 1 ? 0.36 : 0.3, edge);
        if (hash(id + 0.31) > want)
            continue;
        vec2 at = (floor(g) + vec2(hash(id + 1.7), hash(id + 4.3)) * 0.76 + 0.12) * cell;
        float size = (li == 0 ? 9.0 : li == 1 ? 4.6 : 2.0) * (0.6 + 0.8 * hash(id + 2.9)) * lw * unit;
        vec2 d = rot(hash(id + 5.5) * 6.2832) * (frag - at) / size;
        d.y /= 0.4 + 0.6 * hash(id + 8.1); // turned edge-on, some of them
        float f = flake(d, hash(id + 9.7));
        float soft = li == 0 ? 0.55 : li == 1 ? 0.1 : 0.25;
        float a = smoothstep(soft, -soft, f) * (li == 0 ? 0.2 + 0.16 * hash(id + 3.3) : 0.45 + 0.35 * hash(id + 3.3));
        a *= smoothstep(0.1 + 0.2 * float(li), 0.9, boot);
        // Grey, paler on the side that catches the light; a few of the
        // mid ones still smouldering along one edge.
        float lit = clamp(0.5 - d.y * 0.5, 0.0, 1.0);
        vec3 tint = ubuf.ashColor.rgb * (0.55 + 0.3 * hash(id + 6.6) + 0.3 * lit);
        if (li == 1 && hash(id + 11.1) < 0.14) {
            float rim = smoothstep(-0.3, 0.0, f) * smoothstep(0.1, 0.8, d.x);
            tint = mix(tint, ubuf.fireColor.rgb * 1.25, rim * 0.9);
        }
        col = col * (1.0 - a) + tint * a;
        cover = cover + a * (1.0 - cover);
    }

    // ── Embers rising from below ────────────────────────────────────────────
    float rising = smoothstep(0.15, 1.0, uv.y);
    {
        float cell = 96.0 * unit;
        vec2 g = (frag + vec2(0.0, 1.0) * ubuf.drift + vec2(0.0, 50.0) * (1.0 - boot)) / cell;
        vec2 id = floor(g) + 91.3;
        float want = mix(0.02, 0.16, rising) * mix(1.0, 1.6, edge);
        if (hash(id + 0.77) < want) {
            vec2 at = (floor(g) + vec2(hash(id + 2.1), hash(id + 3.7)) * 0.8 + 0.1) * cell;
            vec2 dv = (frag - at) / (lw * unit);
            float r = length(dv);
            float heat = 0.4 + 0.6 * hash(id + 7.3);
            float core = exp(-r * r * 0.55) * heat;
            float halo = exp(-r * 0.42) * 0.22 * heat;
            // The faint streak it leaves below it as it rises.
            float trail = exp(-dv.x * dv.x * 0.8) * smoothstep(0.0, 2.0, dv.y) * (1.0 - smoothstep(2.0, 4.0 + 10.0 * heat, dv.y)) * 0.3 * heat;
            float a = clamp(core + halo + trail, 0.0, 1.0) * smoothstep(0.3, 1.0, boot);
            vec3 tint = mix(ubuf.fireColor.rgb, vec3(1.0, 0.93, 0.8), core * 0.55);
            col = col * (1.0 - a) + tint * a;
            cover = cover + a * (1.0 - cover);
        }
    }

    // The haze, the smoke and the dark beneath the ash and the embers.
    vec3 under = ubuf.smokeColor.rgb * smoke + ubuf.fireColor.rgb * glowFoot;
    float underA = clamp(smoke + glowFoot + dark, 0.0, 1.0);
    vec3 rgb = col + under * (1.0 - cover);
    float a = cover + underA * (1.0 - cover);
    fragColor = vec4(rgb, a) * ubuf.qt_Opacity;
}
