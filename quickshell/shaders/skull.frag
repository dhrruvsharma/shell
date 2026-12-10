#version 440
// A skull, front on, engraved: bone shaded with an engraver's hatching
// (crossed in the deepest shadow) and outlined in ink, after the woodcuts
// and copperplates of the old books of death and magic, for the Grimoire
// desktop theme (modules/lock/themes/grimoire/Skull.qml). Built from
// signed distances: the cranium, the cheekbones, the upper jaw and the
// mandible, with the sockets, the nose and the teeth cut into it. `glow`
// lights a witchfire in each socket. The skull fills the item (100 wide
// by 120 tall); `lineScale` keeps the hatching and the ink a screen
// pixel or more when it's drawn small. Premultiplied.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float itemWidth;
    float itemHeight;
    float glow;        // 0..1, the fire in the sockets
    float hatch;       // px between hatching lines
    float lineScale;   // px of ink per item px, at least
    float worn;        // 0..1, cracks and wear on the bone
    vec4 boneColor;
    vec4 inkColor;
    vec4 fireColor;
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

float sdEllipse(vec2 p, vec2 c, vec2 r) {
    // A cheap ellipse distance, good near the edge.
    vec2 q = (p - c) / r;
    float k = length(q);
    return (k - 1.0) * min(r.x, r.y) / max(0.35, 0.5 + 0.5 * k);
}

float sdBox(vec2 p, vec2 c, vec2 b, float r) {
    vec2 d = abs(p - c) - b + r;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

// A trapezoid, its top half-width r1 at y = -h, its bottom r2 at y = h.
float sdTrapezoid(vec2 p, float r1, float r2, float h) {
    vec2 k1 = vec2(r2, h);
    vec2 k2 = vec2(r2 - r1, 2.0 * h);
    p.x = abs(p.x);
    vec2 ca = vec2(p.x - min(p.x, (p.y < 0.0) ? r1 : r2), abs(p.y) - h);
    vec2 cb = p - k1 + k2 * clamp(dot(k1 - p, k2) / dot(k2, k2), 0.0, 1.0);
    float s = (cb.x < 0.0 && ca.y < 0.0) ? -1.0 : 1.0;
    return s * sqrt(min(dot(ca, ca), dot(cb, cb)));
}

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

float smax(float a, float b, float k) {
    return -smin(-a, -b, k);
}

// The jaw: the upper (maxilla) narrowing to the teeth, and the mandible
// under it, its angles out to the sides and its chin narrower still.
float maxilla(vec2 p) {
    return sdTrapezoid(p - vec2(0.0, 0.44), 0.44, 0.3, 0.2) - 0.05;
}

float mandible(vec2 p) {
    float m = sdTrapezoid(p - vec2(0.0, 0.8), 0.34, 0.2, 0.16) - 0.08;
    float angles = sdEllipse(vec2(abs(p.x), p.y), vec2(0.33, 0.7), vec2(0.11, 0.12));
    return smin(m, angles, 0.08);
}

// The bone's outline (no holes).
float outline(vec2 p) {
    float cranium = sdEllipse(p, vec2(0.0, -0.32), vec2(0.78, 0.74));
    // The temples drawn in a little above the cheekbones.
    cranium = smax(cranium, -sdEllipse(vec2(abs(p.x), p.y), vec2(0.95, 0.12), vec2(0.2, 0.3)), 0.08);
    float cheeks = sdEllipse(vec2(abs(p.x), p.y), vec2(0.5, 0.2), vec2(0.27, 0.17));
    float d = smin(cranium, cheeks, 0.12);
    d = smin(d, maxilla(p), 0.1);
    d = smin(d, mandible(p), 0.05);
    return d;
}

float sockets(vec2 p) {
    vec2 q = vec2(abs(p.x), p.y) - vec2(0.33, 0.08);
    // Tilted down at the outer corner, flattened under the brow.
    float a = -0.22;
    q = mat2(cos(a), -sin(a), sin(a), cos(a)) * q;
    float e = sdEllipse(q, vec2(0.0), vec2(0.21, 0.175));
    return smax(e, -(q.y + 0.155), 0.05);
}

float nose(vec2 p) {
    // A pear, narrow between the eyes and wide at its foot, with the
    // spine's notch at the bottom.
    float t = sdTrapezoid(p - vec2(0.0, 0.36), 0.03, 0.11, 0.11) - 0.035;
    float notch = length(p - vec2(0.0, 0.5)) - 0.035;
    return smax(t, -notch, 0.02);
}

// The teeth follow the curve of the jaw: their rows rise towards the
// corners of the mouth.
vec2 mouth(vec2 p) {
    return vec2(p.x, p.y + 0.45 * p.x * p.x);
}

// The teeth: their band, and the gaps between them (and between the rows).
float teethBand(vec2 p) {
    vec2 q = mouth(p);
    return sdBox(q, vec2(0.0, 0.665), vec2(0.25, 0.085), 0.045);
}

float teethGaps(vec2 p, float px) {
    vec2 q = mouth(p);
    // Narrower towards the corners, as they turn away.
    float w = 0.072 * (1.0 - 0.35 * smoothstep(0.08, 0.26, abs(q.x)));
    float gx = abs(fract(q.x / w + 0.5) - 0.5) * w;
    float row = abs(q.y - 0.665);
    return min(gx, row) - px * 0.6;
}

void main() {
    vec2 res = vec2(ubuf.itemWidth, ubuf.itemHeight);
    vec2 p = (qt_TexCoord0 - 0.5) * vec2(2.0, 2.4);
    // One item px in skull units, and the ink's width.
    float px = 2.0 / max(res.x, 1.0);
    float ink = px * max(1.0, ubuf.lineScale);

    float d = outline(p);
    float hs = sockets(p);
    float hn = nose(p);
    float holes = min(hs, hn);
    float body = smax(d, -holes, 0.02);

    // Pseudo height: the bone swells away from its edges, dips into the
    // holes; lit from the upper left.
    float hgt = sqrt(clamp(-d / 0.5, 0.0, 1.0)) - 0.6 * (1.0 - smoothstep(0.0, 0.16, holes));
    vec2 e = vec2(0.01, 0.0);
    float hx = sqrt(clamp(-outline(p + e.xy) / 0.5, 0.0, 1.0)) - 0.6 * (1.0 - smoothstep(0.0, 0.16, min(sockets(p + e.xy), nose(p + e.xy))));
    float hy = sqrt(clamp(-outline(p + e.yx) / 0.5, 0.0, 1.0)) - 0.6 * (1.0 - smoothstep(0.0, 0.16, min(sockets(p + e.yx), nose(p + e.yx))));
    vec3 n = normalize(vec3(-(hx - hgt) / e.x, -(hy - hgt) / e.x, 3.2));
    vec3 l = normalize(vec3(-0.55, -0.7, 0.6));
    float shade = clamp(dot(n, l) * 1.15, 0.0, 1.0);
    // The cheeks hollow under the cheekbones; the temples and the jaw's
    // sides fall into shadow.
    shade *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.12, abs(p.y - 0.47))) * smoothstep(0.22, 0.42, abs(p.x));
    shade *= 1.0 - 0.3 * smoothstep(0.55, 0.85, abs(p.x)) * step(p.y, 0.3);

    // Hatching: lines across at 45 degrees where it's shaded, crossed the
    // other way where it's darkest.
    float sp = max(ubuf.hatch, 2.0) * px;
    float h1 = abs(fract((p.x + p.y) / sp) - 0.5) * sp;
    float h2 = abs(fract((p.x - p.y) / sp) - 0.5) * sp;
    float dark = 1.0 - shade;
    float w1 = sp * 0.5 * smoothstep(0.32, 0.95, dark) * 0.8;
    float w2 = sp * 0.5 * smoothstep(0.62, 1.0, dark) * 0.7;
    float hatchInk = max(1.0 - smoothstep(w1 - px * 0.5, w1 + px * 0.5, h1), 1.0 - smoothstep(w2 - px * 0.5, w2 + px * 0.5, h2));
    hatchInk *= step(0.001, w1);

    // Wear: a crack down the crown, and pits.
    float worn = ubuf.worn;
    float crackLine = abs(p.x - 0.12 - 0.08 * sin(p.y * 9.0) - 0.04 * noise(p * 14.0));
    float crack = worn * (1.0 - smoothstep(ink * 0.6, ink * 1.6, crackLine)) * smoothstep(-0.2, -0.75, p.y) * step(-0.95, p.y);
    float pits = worn * smoothstep(0.86, 0.92, noise(p * 30.0) * 0.6 + noise(p * 61.0) * 0.4) * 0.35;

    // The teeth: bone between ink gaps, and a line round the band.
    float tb = teethBand(p);
    float gaps = teethGaps(p, ink);
    float teethInk = (1.0 - smoothstep(-ink * 0.5, ink * 0.5, gaps)) * (1.0 - smoothstep(-ink, ink, tb));
    float teethEdge = 1.0 - smoothstep(ink * 0.5, ink * 1.5, abs(tb));

    // Where the mandible meets the upper jaw, and the line under the
    // cheekbone.
    float jawLine = abs(mandible(p));
    float jawInk = (1.0 - smoothstep(ink * 0.5, ink * 1.4, jawLine)) * step(0.6, p.y) * step(0.29, abs(p.x)) * 0.9;
    float cheekLine = abs(sdEllipse(vec2(abs(p.x), p.y), vec2(0.5, 0.2), vec2(0.27, 0.17)));
    float cheekInk = (1.0 - smoothstep(ink * 0.5, ink * 1.3, cheekLine)) * step(0.26, p.y) * step(0.4, abs(p.x)) * 0.8;

    // Ink: the outline, round the holes, the hatching and the details.
    float edge = 1.0 - smoothstep(ink * 0.6, ink * 1.8, abs(body));
    float inkA = max(max(edge, hatchInk * 0.85), max(max(teethInk, teethEdge * 0.9), max(jawInk, cheekInk)));
    inkA = max(inkA, max(crack, pits));

    float inside = 1.0 - smoothstep(-px, px, body);
    float inHole = 1.0 - smoothstep(-px, px, holes);
    float silhouette = 1.0 - smoothstep(-px, px, d);

    vec3 bone = ubuf.boneColor.rgb * (0.82 + 0.22 * shade) * (0.95 + 0.08 * noise(p * 9.0));
    vec3 col = mix(bone, ubuf.inkColor.rgb, inkA);
    // The holes: black, deepest at their middles.
    vec3 hole = ubuf.inkColor.rgb * (0.6 + 0.4 * smoothstep(-0.12, 0.0, holes));
    col = mix(col, hole, inHole);
    float a = max(inside, inHole * silhouette);

    // Witchfire in the sockets: a point of flame in each, its light spilling
    // over the rim.
    vec2 q = vec2(abs(p.x) - 0.33, p.y - 0.1);
    float r = length(q * vec2(1.0, 1.25));
    float core = exp(-r * r * 260.0);
    float halo = exp(-r * r * 26.0) * 0.55;
    float fire = ubuf.glow * clamp(core + halo, 0.0, 1.0);
    vec3 fireCol = mix(ubuf.fireColor.rgb, vec3(1.0, 0.96, 0.85), core * 0.7);
    col = mix(col, fireCol, fire * (inHole * 0.95 + (1.0 - inHole) * 0.35 * smoothstep(0.3, 0.0, r)));
    // The light thrown past the skull.
    float spill = ubuf.glow * exp(-r * r * 9.0) * 0.4 * (1.0 - a);
    col = mix(col, ubuf.fireColor.rgb, spill / max(a + spill, 1e-4));
    a = a + spill * (1.0 - a);

    fragColor = vec4(col * a, a) * ubuf.qt_Opacity;
}
