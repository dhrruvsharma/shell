pragma ComponentBehavior: Bound
import QtQuick
import qs.services as Services

// A picture of the frame round a screen this item's size, its pieces
// (components/FramePiece) where the live ones lie (modules/bar/BarFrame):
// the far side and the two sides, not the bar's own strip, which draws the
// frame's sides as far as its surface goes. Only while the bar frames the
// screen (services/StripShape.frame); for the customizer's plates, and to
// see the frame whole off the desktop.
Item {
    id: root

    property string barEdge: Services.BarLayout.edge
    // Panels in the bar's corners lying along the sides, as on the desktop.
    property bool live: false

    visible: Services.StripShape.frame > 0

    Repeater {
        model: ["far", "start", "end"]

        FramePiece {
            id: cell

            required property string modelData
            readonly property rect box: Services.StripShape.frameRect(cell.piece, root.barEdge, root.width, root.height)

            role: cell.modelData
            barEdge: root.barEdge
            live: root.live
            x: cell.box.x
            y: cell.box.y
            width: cell.box.width
            height: cell.box.height
        }
    }
}
