#version 440
// The clipboard's scroll (modules/clipboard): the sheet, and what it's
// wound on. `part` says which of them an item is:
//   0  the sheet hanging open: a band of the cloth it's mounted on across
//      the head, and under it the theme's paper, `run` px of it gone by,
//      between two strips of the same cloth
//   1  a cylinder lying across the item and turned at both ends: the rod
//      at the head (bare), or the roll at the foot, which is what's left
//      of the sheet wound on its own rod, so its cloth back shows. It has
//      turned by `run` px.
// Lit from above and a little to the left.
//
// The patterns, the noise and the finials' profiles are looked up in
// textures drawn beforehand (scripts/bake-scroll-tiles.py): worked out here
// they took some drivers half a second to compile. Keep this short.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float part;
    float itemWidth;
    float itemHeight;
    float run;

    // The sheet
    vec4 paper;
    vec4 shade;       // aged edges and shadows
    vec4 ink;         // what's printed on it is in this
    float grain;      // 0..1
    float fibres;     // 0..1
    float age;        // 0..1
    float mount;      // the cloth strips' width, px
    float holes;      // 1: tractor holes down both sides
    float deckle;     // ragged sides, px
    float band;       // the cloth across the head, px (it stays put)

    // The cloth: ground, figure and a thread through it, and its tile's size
    vec4 clothA;
    vec4 clothB;
    vec4 clothC;
    vec2 clothSize;
    vec2 printSize;

    // The cylinder
    float bodyR;      // the wound sheet's radius (0: a bare rod)
    float bodyInset;  // where it starts, from either end
    float coreR;      // the rod's radius
    float knobR;      // the finials' radius and length
    float knobLen;
    float knob;       // which of the profiles
    vec4 rodA;        // the rod's two tones, how its grain runs (px across
    vec4 rodB;        // and along to a cloud of the noise) and where the one
    vec4 rodGrain;    // turns into the other
    vec4 knobA;
    float gloss;      // 0..1
    float glow;       // 0..1, a lit tube's
} ubuf;

layout(binding = 1) uniform sampler2D clothTile;
layout(binding = 2) uniform sampler2D printTile;
layout(binding = 3) uniform sampler2D noiseTile;
layout(binding = 4) uniform sampler2D knobTile;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Clouds 32 px across, and at 1:1 the paper's dark and light fibres.
vec3 noise(vec2 p) {
    return texture(noiseTile, fract(p / 256.0)).rgb;
}

// A line `w` px wide where `d` (px) is 0.
float line(float d, float w) {
    return smoothstep(w * 0.5 + 0.6, w * 0.5 - 0.4, abs(d));
}

vec3 cloth(vec2 p) {
    vec2 m = texture(clothTile, fract(p / ubuf.clothSize)).rg;
    vec3 c = mix(mix(ubuf.clothA.rgb, ubuf.clothB.rgb, m.r * ubuf.clothB.a), ubuf.clothC.rgb, m.g * ubuf.clothC.a);
    // The weave itself, too fine to see but as a softness in the light.
    return c * (0.97 + 0.06 * hash(floor(p)));
}

vec4 sheet(vec2 px, vec2 res) {
    // The point on the paper, wherever that has got to.
    vec2 p = vec2(px.x, px.y + ubuf.run);
    float below = px.y - ubuf.band;
    float head = step(below, 0.0);
    float ex = min(px.x, res.x - px.x);
    float lum = dot(ubuf.paper.rgb, vec3(0.2126, 0.7152, 0.0722));

    float s = px.x < res.x * 0.5 ? 20.0 : 150.0;
    float rag = (noise(vec2(p.y * 2.46, s)).r - 0.47) * 2.2 + (noise(vec2(p.y * 12.3, s + 60.0)).r - 0.5) * 0.5;
    float torn = ex - ubuf.deckle * clamp(0.5 + rag, 0.0, 1.2);
    float alpha = ubuf.deckle > 0.0 ? max(head, smoothstep(-0.7, 0.7, torn)) : 1.0;
    ex = mix(torn, ex, head);

    // Its grain and fibres, and what age has done to it.
    vec3 n = noise(p);
    float tex = ((hash(floor(p)) - 0.5) * 0.035 + (noise(p * 0.84 + 31.0).r - 0.5) * 0.06) * ubuf.grain;
    tex += (n.b * 0.03 - n.g * 0.05) * ubuf.fibres;
    vec3 c = ubuf.paper.rgb + tex * (lum > 0.45 ? 1.0 : 0.7);
    float a = exp(-max(0.0, ex) / 12.0) * 0.4 + exp(-max(0.0, ex) / 70.0) * 0.1;
    a += smoothstep(0.6, 0.8, noise(p * 0.27 + 90.0).r) * 0.16;
    c = mix(c, ubuf.shade.rgb, clamp(a * ubuf.age, 0.0, 1.0));
    c = mix(c, ubuf.ink.rgb, texture(printTile, fract(p / ubuf.printSize)).r);

    // Tractor holes, and the perforation the strip tears off by.
    if (ubuf.holes * (1.0 - head) > 0.5) {
        float r = length(vec2(ex - 11.0, mod(p.y, 22.0) - 11.0));
        alpha *= smoothstep(3.3, 4.3, r);
        c = mix(c, ubuf.shade.rgb, exp(-max(0.0, r - 4.0) / 1.2) * 0.35);
        c = mix(c, ubuf.ink.rgb, line(ex - 22.0, 0.9) * step(2.0, mod(p.y, 5.0)) * 0.28);
    }

    // The cloth down either side, a thread where it meets the paper, which
    // lies a hair lower; and across the head, with a narrow strip of
    // another along its foot and its shadow on the paper.
    vec3 m = cloth(head > 0.5 ? px : p) * (0.86 + 0.14 * smoothstep(0.0, 5.0, ex));
    float mounted = step(0.5, ubuf.mount);
    c = mix(c, ubuf.shade.rgb, mounted * exp(-max(0.0, ex - ubuf.mount) / 3.5) * 0.2);
    c = mix(c, m, mounted * smoothstep(ubuf.mount + 0.5, ubuf.mount - 0.5, ex));
    c = mix(c, ubuf.clothC.rgb, mounted * line(ex - ubuf.mount, 1.3) * 0.85);
    vec3 strip = mix(ubuf.clothA.rgb, mix(ubuf.clothB.rgb, ubuf.clothC.rgb, step(0.01, ubuf.clothC.a)), 0.55);
    strip *= 0.93 + 0.14 * noise(vec2(px.x * 23.0, px.y * 6.4)).r;
    m = mix(m, strip, smoothstep(-7.5, -6.5, below)) * (1.0 - 0.36 * line(below + 7.2, 1.2));
    float under = max(0.0, below);
    c = mix(c * (1.0 - 0.42 * exp(-under / 2.6) - 0.2 * exp(-under / 9.0)), m, head);

    // It hangs in the rod's shadow at the head, bows a little across, and
    // at the foot swells towards you before it dips in behind the roll.
    float across = px.x / res.x - 0.5;
    float foot = res.y - px.y;
    c *= 1.0 - 0.03 * across - 0.09 * pow(abs(across) * 2.0, 5.0);
    c *= 1.0 - 0.5 * exp(-px.y / 6.0) - 0.12 * exp(-px.y / 24.0);
    c += 0.05 * exp(-pow((foot - 34.0) / 17.0, 2.0)) * (0.4 + lum);
    c *= 1.0 - 0.55 * exp(-foot / 6.0) - 0.16 * exp(-foot / 20.0);

    return vec4(clamp(c, 0.0, 1.0) * alpha, alpha);
}

// How thick a finial is at `e` px from its tip.
float turned(float e) {
    vec2 t = texture(knobTile, vec2(clamp(e / ubuf.knobLen, 0.004, 0.996), (ubuf.knob + 0.5) / 8.0)).rg;
    return mix(t.r * 1.2 * ubuf.knobR, ubuf.coreR, t.g);
}

vec4 cylinder(vec2 px, vec2 res) {
    float y = px.y - res.y * 0.5;
    float e = min(px.x, res.x - px.x);
    float knob = step(e, ubuf.knobLen);
    float wound = ubuf.bodyR > 0.0 ? step(ubuf.bodyInset, e) : 0.0;
    float R = max(0.01, knob > 0.5 ? turned(e) : wound > 0.5 ? ubuf.bodyR : ubuf.coreR);
    float cover = smoothstep(0.65, -0.65, abs(y) - R);

    float slope = knob * clamp((turned(e + 0.8) - turned(e - 0.8)) / 1.6, -1.6, 1.6);
    float ny = clamp(y / R, -0.999, 0.999);
    float around = R * asin(ny) - ubuf.run;
    // A bolt's head has flats.
    if (knob > 0.5 && ubuf.knob == 4.0)
        ny = sin(floor(asin(ny) * 0.955 + 0.5) * 1.047) * 0.92;
    float nz = sqrt(1.0 - ny * ny);
    vec3 n = normalize(vec3((px.x < res.x * 0.5 ? -1.0 : 1.0) * slope, ny, nz));
    vec3 L = normalize(vec3(-0.34, -0.74, 0.58));
    float nh = max(0.0, dot(n, normalize(L + vec3(0.0, 0.0, 1.0))));

    // The roll: the cloth, and the layers of the sheet at either end.
    float w = e - ubuf.bodyInset;
    vec3 roll = mix(cloth(vec2(px.x, around)), ubuf.paper.rgb * 0.92, smoothstep(2.2, 0.8, w) * 0.8);
    roll *= 1.0 - 0.2 * line(w - 2.8, 0.9) - 0.12 * line(w - 5.0, 0.8);
    // The rod, into which it goes, and its finials (ridged, on a wheel).
    vec2 at = vec2(px.x, around);
    vec3 rod = mix(ubuf.rodA.rgb, ubuf.rodB.rgb, smoothstep(ubuf.rodGrain.z, ubuf.rodGrain.w, noise(at * ubuf.rodGrain.xy).r));
    rod *= 1.0 - 0.55 * exp(-max(0.0, -w) / 2.5) * step(0.5, ubuf.bodyR);
    vec3 tip = ubuf.knobA.rgb * (0.95 + 0.1 * noise(at * vec2(24.0, 6.0)).r);
    tip *= ubuf.knob == 7.0 ? 0.72 + 0.4 * step(1.6, mod(around, 3.4)) : 1.0;

    float bare = 1.0 - wound;
    vec3 c = mix(mix(rod, tip, knob), roll, wound);
    float shine = mix(pow(nh, mix(14.0, 80.0, ubuf.gloss)) * mix(0.12, 0.75, ubuf.gloss),
                      pow(nh, 9.0) * 0.12 + pow(nh, 50.0) * 0.1 * ubuf.gloss, wound);
    vec3 lit = c * (0.36 + 0.84 * max(0.0, dot(n, L))) + shine;
    // Light coming back up off what's below, and the dark along the rim.
    lit += c * 0.12 * max(0.0, ny);
    lit *= 0.62 + 0.38 * smoothstep(0.0, 0.45, nz);

    // A lit tube: white at its heart, the colour round it, and beyond.
    float tube = ubuf.glow * bare * (1.0 - knob);
    lit = mix(lit, mix(ubuf.rodA.rgb, vec3(1.0), pow(nz, 5.0) * 0.8), tube);
    float halo = ubuf.glow * bare * exp(-max(0.0, abs(y) - R) / 5.0) * 0.42 * (1.0 - cover) * smoothstep(0.0, 16.0, e);
    return vec4(clamp(lit, 0.0, 1.0) * cover + ubuf.rodA.rgb * halo, cover + halo * 0.35);
}

void main() {
    vec2 res = vec2(ubuf.itemWidth, ubuf.itemHeight);
    vec2 px = qt_TexCoord0 * res;
    fragColor = (ubuf.part < 0.5 ? sheet(px, res) : cylinder(px, res)) * ubuf.qt_Opacity;
}
