pragma Singleton
import QtQuick
import Quickshell
import qs.colors

// The bar as one surface (BarSettings.flat: one strip, or floating) and the
// panels that come out of it: their shape, as the desktop theme has it, and
// where the panels join the strip.
//
// Shape: the strip's ends turn down into the screen's sides, and each panel
// leaves the strip's inner edge, through a fillet of the theme's kind: a
// curve ("arc"), a cut ("cut"), steps ("step") or none ("none": a square
// shoulder); `r` is its size. A panel's free corners are rounded, cut,
// stepped or square the same way (`corner`, size `c`). `trim` is what more
// the theme runs along the strip's inner edge: Broadsheet's rules,
// Observatory's graduation, Devaloka's temple border, Abyss's light,
// Wasteland's rivets, Siege's battlements, Sekiro's gauge tick, Grimoire's
// thorns.
//
// Floating (BarSettings.floating), the strip is a pill of its own: `lift`
// clear of the screen's edge and `side` in from its sides, its four corners
// the theme's (`ends`), the outline all the way round it. Its inner edge
// stays where the strip's is, so the panels come out of it the same way.
//
// Framed (BarSettings.framed), the strip's band goes on round the screen's
// other edges, `frame` thick: its ends turn down into the frame's sides
// rather than the screen's, through the same fillets, and the frame's far
// side turns up into them the same way, so the desktop sits in one surface
// with the theme's inner corners, the hairline and the trim all the way
// round (modules/bar/BarFrame, `framePiece`). A panel in the bar's corner
// lies against the frame's side there (`cornerInset` in from the screen's)
// and joins it through a fillet of its own.
//
// Joints: a panel hanging from the strip reports, while it's out, the
// stretch its body takes along the strip (`from`, `to`: screen px along the
// bar), how far it has come out past the strip's inner edge (`depth`), and
// whether it lies against the bar's start or far end (`start`, `end`: in a
// corner, joined to the screen's side there too; floating, flush with the
// pill's end, which runs straight on down its side). The strip
// (components/StripBand) draws the fillets either side of it and runs its
// outline down them; the panel (components/StripDrawer) draws its body from
// there, so the outline goes on round it unbroken, though the two are
// surfaces of their own.
//
// Paths are SVG path strings in "flat" coordinates: lying along the top of
// the screen, x along the bar, y away from the screen's edge. StripBand and
// StripDrawer turn them onto the bar's edge.
Singleton {
    id: root

    readonly property var look: DesktopTheme.look
    // Whether the bar is one surface on the screen now (not in minimal
    // mode), and whether that surface is the floating pill.
    readonly property bool active: BarSettings.flat && BarLayout.shown
    readonly property bool floating: BarSettings.floating
    // Whether the strip frames the screen now, and how thick the frame is
    // (0 when it doesn't).
    readonly property bool framed: root.active && BarSettings.framed
    readonly property int frame: root.framed ? BarSettings.frameWidth : 0

    readonly property var styles: ({
            round: { fillet: "arc", r: 18, corner: "arc", c: 20, trim: "" },
            pill: { fillet: "arc", r: 22, corner: "arc", c: 26, trim: "" },
            soft: { fillet: "arc", r: 16, corner: "arc", c: 18, trim: "" },
            pebble: { fillet: "arc", r: 16, corner: "arc", c: 22, trim: "", uneven: true },
            seal: { fillet: "arc", r: 9, corner: "arc", c: 5, trim: "" },
            lume: { fillet: "arc", r: 12, corner: "arc", c: 12, trim: "lume" },
            zari: { fillet: "arc", r: 10, corner: "arc", c: 8, trim: "temple" },
            scale: { fillet: "arc", r: 9, corner: "arc", c: 9, trim: "ticks" },
            plate: { fillet: "arc", r: 6, corner: "arc", c: 3, trim: "rivets" },
            cusp: { fillet: "arc", r: 10, corner: "cut", c: 7, trim: "" },
            chamfer: { fillet: "cut", r: 12, corner: "cut", c: 10, trim: "" },
            neon: { fillet: "cut", r: 12, corner: "cut", c: 12, trim: "" },
            posture: { fillet: "cut", r: 14, corner: "cut", c: 8, trim: "gauge" },
            deco: { fillet: "step", r: 12, corner: "step", c: 9, trim: "" },
            square: { fillet: "none", r: 0, corner: "none", c: 0, trim: "" },
            print: { fillet: "none", r: 0, corner: "none", c: 0, trim: "rules" },
            crenel: { fillet: "none", r: 0, corner: "none", c: 0, trim: "merlons" },
            thorn: { fillet: "arc", r: 10, corner: "arc", c: 4, trim: "thorns" }
        })
    readonly property var style: root.styles[root.look.shape] ?? root.styles.round

    // How far the trim stands proud of the strip's inner edge (Siege's
    // battlements, Grimoire's thorns), and how far below that edge the
    // strip draws (its fillets, and the trim): the bar's surface is that
    // much deeper.
    readonly property int proud: root.style.trim === "merlons" ? 5 : root.style.trim === "thorns" ? 4 : 0
    readonly property int overhang: root.active ? Math.max(root.style.r, root.proud) : 0

    // Floating: how far the pill stands off the screen's edge and in from
    // its sides (the bar's ends), and so how thick it is.
    readonly property int lift: root.floating ? 6 : 0
    readonly property int side: root.floating ? BarSettings.inset : 0
    readonly property int thickness: BarLayout.size - root.lift
    // The pill's corners, in the panels' kind (`style.corner`): rounded as
    // the theme rounds what's on the bar (Wabi-sabi's each differently),
    // or cut or stepped as it does a panel's. Clockwise from the corner at
    // the bar's start on the screen's edge, as the band lies along the top.
    readonly property var ends: {
        if (!root.floating)
            return [0, 0, 0, 0];
        const half = root.thickness / 2;
        const size = root.style.corner === "arc" ? DesktopTheme.radius(root.look, half, root.thickness)
            : root.style.corner === "none" ? 0 : root.style.c;
        return [0, 1, 2, 3].map(i => Math.max(0, Math.min(half, DesktopTheme.corner(root.look, size, i))));
    }
    readonly property real endR: Math.max(root.ends[0], root.ends[1], root.ends[2], root.ends[3])

    // The outline: the theme's hairline (HUD's faint one), else the bar's
    // outline when that's on, else none.
    readonly property color line: root.look.shape === "chamfer" ? Colors.withAlpha(Colors.on_surface, BarSettings.outline ? 0.3 : 0.16)
        : root.look.border ? DesktopTheme.borderColor(root.look)
        : BarSettings.outline ? BarSettings.outlineColor : "transparent"
    readonly property bool lined: Qt.color(root.line).a > 0

    // The strip's colour, and the panels': the same, though never so faint
    // that what's in a panel stops reading.
    readonly property color band: BarSettings.band
    readonly property color panel: Colors.withAlpha(BarSettings.fill, Math.max(BarSettings.fillOpacity, 0.86))

    // ── Joints ───────────────────────────────────────────────────────────────
    // [{ key, from, to, depth, start, end }], by `from`.
    property var joins: []

    // (Past the deepest fillet a panel's depth changes nothing here: it's
    // kept no deeper, so a panel unfolding further doesn't redraw the strip
    // every frame.)
    function join(key, from, to, depth, start, end) {
        const j = { key: key, from: Math.round(from), to: Math.round(to), depth: Math.max(0, Math.min(depth, 40)), start: !!start, end: !!end };
        const old = root.joins.find(x => x.key === key);
        if (old && old.from === j.from && old.to === j.to && Math.abs(old.depth - j.depth) < 0.01 && old.start === j.start && old.end === j.end)
            return;
        root.joins = root.joins.filter(x => x.key !== key).concat([j]).sort((a, b) => a.from - b.from);
    }

    function part(key) {
        if (root.joins.some(x => x.key === key))
            root.joins = root.joins.filter(x => x.key !== key);
        root.lean(key, false, 0);
    }

    // Framed, a panel in the bar's corner lies against the frame's side
    // there, down to where its fillet into that side ends: how far, from
    // the strip's inner edge, it reports here (`start`: in the corner at
    // the bar's start), and the frame keeps its line and trim off that
    // stretch. Kept apart from the joints, as it changes all the while the
    // panel unfolds and only the frame's sides go by it.
    property var leans: []
    readonly property real leanStart: root.leans.reduce((m, x) => x.start ? Math.max(m, x.len) : m, 0)
    readonly property real leanEnd: root.leans.reduce((m, x) => x.start ? m : Math.max(m, x.len), 0)

    function lean(key, start, len) {
        const n = Math.max(0, len);
        const old = root.leans.find(x => x.key === key);
        if (n <= 0) {
            if (old)
                root.leans = root.leans.filter(x => x.key !== key);
            return;
        }
        if (old && old.start === !!start && old.len === n)
            return;
        root.leans = root.leans.filter(x => x.key !== key).concat([{ key: key, start: !!start, len: n }]);
    }

    // A joint's fillet, as big as the theme has it, or as deep as the panel
    // has come out while it's still coming.
    function filletOf(depth) {
        return Math.max(0, Math.min(root.style.r, depth));
    }

    // How near the screen's sides (the bar's ends) a panel may come out of
    // the strip and keep a stretch of it either side of the fillets;
    // nearer, it goes into the corner (CalendarWindow): against the
    // screen's side, or the frame's (`frame` in), or, floating, flush with
    // the pill's end, `side` in. `cornerInset` is how far in that is.
    readonly property real cornerRoom: root.floating ? root.side + root.endR + root.style.r + 24 : root.frame + 2 * root.style.r + 24
    readonly property int cornerInset: root.floating ? root.side : root.frame
    // The room a panel in a corner keeps past its body for the fillet into
    // the screen's side (or the frame's); none floating, where its far
    // corners are its own.
    readonly property real cornerFoot: root.floating ? 0 : root.style.r

    // ── The frame ────────────────────────────────────────────────────────────
    // Its pieces round a bar on `edge`, each a surface of its own: "far",
    // along the opposite edge, its ends turning up into the frame's sides
    // through the theme's fillets; "start" and "end", down the screen's
    // sides at the bar's start and far end (the left and right of a lying
    // bar, the top and bottom of a standing one), between the bar's surface
    // and the far piece's. The bar's own surface draws the frame's sides
    // as far as it reaches, and the fillets where the strip meets them
    // (components/StripBand's `sides`).
    //
    // Each is `thick` deep from its own `edge`: the frame's band, and what
    // it draws past the band's inner edge (`foot`: the far piece's fillets,
    // Siege's battlements). The sides keep `near` clear of the bar's edge
    // and `far` of the opposite one, where the bar's and the far piece's
    // surfaces are.
    function framePiece(role, edge) {
        const merlons = root.proud;
        const vertical = edge === "left" || edge === "right";
        if (role === "far") {
            const foot = Math.max(root.style.r, merlons);
            return { role: role, edge: BarLayout.opposite(edge), thick: root.frame + foot, foot: foot, near: 0, far: 0 };
        }
        return {
            role: role,
            edge: role === "start" ? (vertical ? "top" : "left") : (vertical ? "bottom" : "right"),
            thick: root.frame + merlons,
            foot: merlons,
            near: BarLayout.size + root.overhang,
            far: root.frame + Math.max(root.style.r, merlons)
        };
    }

    // A piece's box on a screen `sw` by `sh` (for pictures of the frame
    // laid out on the whole screen; the live pieces are anchored).
    function frameRect(piece, edge, sw, sh) {
        const across = piece.edge === "top" || piece.edge === "bottom";
        const len = (across ? sw : sh) - piece.near - piece.far;
        // Along its edge it starts past the bar (its start or end of the
        // screen's side, as the bar lies) or past the far piece.
        const from = edge === "top" || edge === "left" ? piece.near : piece.far;
        const x = piece.edge === "right" ? sw - piece.thick : across ? from : 0;
        const y = piece.edge === "bottom" ? sh - piece.thick : across ? 0 : from;
        return Qt.rect(x, y, across ? len : piece.thick, across ? piece.thick : len);
    }

    // ── Paths ────────────────────────────────────────────────────────────────

    function _n(v) {
        return (Math.round(v * 100) / 100).toString();
    }

    // A turn from P round the corner K to Q (the current point is P), as
    // `kind` has it; an arc's centre is P + Q - K, so the one function does
    // a panel's rounded corners and the fillets that turn the other way.
    function turn(kind, P, K, Q) {
        const size = Math.hypot(P.x - K.x, P.y - K.y);
        if (size < 0.01 || kind === "none")
            return " L " + root._n(Q.x) + " " + root._n(Q.y);
        if (kind === "arc") {
            const C = { x: P.x + Q.x - K.x, y: P.y + Q.y - K.y };
            const cross = (P.x - C.x) * (Q.y - C.y) - (P.y - C.y) * (Q.x - C.x);
            return " A " + root._n(size) + " " + root._n(size) + " 0 0 " + (cross > 0 ? 1 : 0) + " " + root._n(Q.x) + " " + root._n(Q.y);
        }
        if (kind === "step") {
            // Two steps in towards the corner.
            const n = 2;
            const a = { x: (P.x - K.x) / n, y: (P.y - K.y) / n };
            const b = { x: (Q.x - K.x) / n, y: (Q.y - K.y) / n };
            let s = "", x = P.x, y = P.y;
            for (let i = 0; i < n; i++) {
                x += b.x;
                y += b.y;
                s += " L " + root._n(x) + " " + root._n(y);
                x -= a.x;
                y -= a.y;
                s += " L " + root._n(x) + " " + root._n(y);
            }
            return s;
        }
        return " L " + root._n(Q.x) + " " + root._n(Q.y);
    }

    // A run of straight edges (each along x or y) through `pts`, turning
    // at each point between the ends as its `kind` and `size` say. With
    // `d`, the run is moved that far towards its filled side, which lies
    // to the left of the way it runs (a hairline `d` = half its width in
    // from the edge stays sharp); the turns grow or shrink to keep their
    // centres.
    function trace(pts, d) {
        const dir = (p, q) => {
            const dx = q.x - p.x, dy = q.y - p.y, l = Math.hypot(dx, dy) || 1;
            return { x: dx / l, y: dy / l };
        };
        const left = u => ({ x: u.y, y: -u.x });
        let s = "";
        for (let i = 0; i < pts.length; i++) {
            const p = pts[i];
            const uin = i > 0 ? dir(pts[i - 1], p) : null;
            const uout = i < pts.length - 1 ? dir(p, pts[i + 1]) : null;
            const nin = uin ? left(uin) : { x: 0, y: 0 };
            const nout = uout ? left(uout) : { x: 0, y: 0 };
            const o = { x: p.x + d * (nin.x + nout.x), y: p.y + d * (nin.y + nout.y) };
            if (i === 0) {
                s += "M " + root._n(o.x) + " " + root._n(o.y);
                continue;
            }
            if (i === pts.length - 1 || !(p.size > 0) || p.kind === "none") {
                s += " L " + root._n(o.x) + " " + root._n(o.y);
                continue;
            }
            // Turning right, the filled side is outside the turn (a fillet):
            // moved in, it grows; turning left (a corner), it shrinks.
            const right = uin.x * uout.y - uin.y * uout.x > 0;
            const k = p.kind === "cut" ? 0.586 : 1;
            const size = Math.max(0, p.size + (right ? 1 : -1) * d * k);
            const P = { x: o.x - uin.x * size, y: o.y - uin.y * size };
            const Q = { x: o.x + uout.x * size, y: o.y + uout.y * size };
            s += " L " + root._n(P.x) + " " + root._n(P.y) + root.turn(p.kind, P, o, Q);
        }
        return s;
    }
}
