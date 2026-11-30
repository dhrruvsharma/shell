pragma ComponentBehavior: Bound
import QtQuick
import qs.services as Services

// One piece of the frame round the screen (services/StripShape.framePiece):
// its band of the strip's colour, with the strip's hairline and the theme's
// trim along its inner edge, filling the surface it's on (modules/bar/
// BarFrame) or its box in a picture of the frame (components/ScreenFrame).
// `role` is "far" (along the edge opposite the bar, its ends turning up
// into the frame's sides through the theme's fillets), "start" or "end"
// (the sides at the bar's start and far end); `barEdge` is the edge the bar
// lies on.
Item {
    id: root

    property string role: "far"
    property string barEdge: Services.BarLayout.edge
    // Whether a panel in the bar's corner may lie along it (the live
    // frame's do; pictures of it show none).
    property bool live: true

    readonly property var piece: Services.StripShape.framePiece(root.role, root.barEdge)
    readonly property string edge: root.piece.edge
    readonly property bool vertical: root.edge === "left" || root.edge === "right"
    readonly property int t: Services.StripShape.frame
    // A side runs from its top (or left) end, which is the bar's end of it
    // when the bar lies along the top or stands on the left.
    readonly property bool barFirst: root.barEdge === "top" || root.barEdge === "left"
    // How far along a side, from the bar's end of it, a panel in that
    // corner lies against it: the panel reports it from the strip's inner
    // edge, and the bar's surface (which draws the frame's sides as far as
    // it goes) takes the first of it.
    readonly property real lean: !root.live || root.role === "far" ? 0
        : Math.max(0, (root.role === "start" ? Services.StripShape.leanStart : Services.StripShape.leanEnd) - Services.StripShape.overhang)

    // Its band draws a pixel past its ends (and past the screen's edge);
    // the surface clips that, and so does this in a picture, where the
    // pieces lie side by side.
    clip: true

    StripBand {
        x: root.edge === "right" ? root.width - width : 0
        y: root.edge === "bottom" ? root.height - height : 0
        width: root.vertical ? root.t : root.width
        height: root.vertical ? root.height : root.t
        edge: root.edge
        joins: []
        floating: false
        ends: root.role === "far"
        sides: root.role === "far" ? root.t : 0
        foot: root.piece.foot
        leanStart: root.barFirst ? root.lean : 0
        leanEnd: root.barFirst ? 0 : root.lean
        piece: root.role === "far" ? "far" : "side"
    }
}
