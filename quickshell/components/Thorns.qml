import QtQuick
import QtQuick.Shapes

// Grimoire's briar (ThemeShapes.thorns): thorns growing out of a straight
// edge along this item's width, from its y = 0, up (`dir` -1) or down
// (`dir` 1). The item is the edge itself (no height): put it on the line
// they grow from. They draw past it, never take input, and the same `seed`
// grows the same thorns.
Shape {
    id: briar

    property real pitch: 24
    property real size: 3.5
    property int dir: -1
    property real seed: 1
    property color color: "white"

    height: 0
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: briar.color
        strokeColor: "transparent"
        strokeWidth: 0

        PathSvg {
            path: ThemeShapes.thorns(0, 0, briar.width, briar.dir, briar.pitch, briar.size, briar.seed)
        }
    }
}
