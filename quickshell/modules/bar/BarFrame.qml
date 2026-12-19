pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.services as Services

// The frame (services/BarSettings, form "frame"; services/StripShape has
// its shape): the bar's strip carried on round the screen's other edges,
// so the desktop sits in one surface of the strip's colour, its inner
// corners the desktop theme's fillets, the hairline and the theme's trim
// all the way round. The bar's own surface (Bar.qml) draws the frame's
// sides as far as it reaches, and the fillets where the strip meets them;
// here are the rest of them and the far side, each a thin surface of its
// own (components/FramePiece) that only repaints when the look changes,
// and a sliver on each of those edges holding its exclusive zone, so the
// windows keep inside the frame (Hyprland's gaps_out clear of it) and so
// does what keeps clear of the bar (services/BarLayout.reserve*).
//
// The pieces lie on the Bottom layer: under every panel of the shell's
// (those that come out of the screen's edges come out over it) and under
// windows, which keep clear of it anyway. They never take the pointer, so
// the hover strips on the screen's edges (shell.qml) work through them.
Scope {
    id: root

    // Every frame piece and its reserve belong to the bar's output.
    property var outputScreen: null

    readonly property string edge: Services.BarLayout.edge
    readonly property int thickness: Services.StripShape.frame

    Variants {
        model: ["far", "start", "end"]

        Scope {
            id: side

            required property string modelData
            readonly property var piece: Services.StripShape.framePiece(side.modelData, root.edge)
            readonly property bool across: side.piece.edge === "top" || side.piece.edge === "bottom"

            // The frame's room on its edge.
            PanelWindow {
                screen: root.outputScreen
                WlrLayershell.namespace: "quickshell:frame-zone"
                WlrLayershell.layer: WlrLayer.Background
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Normal
                exclusiveZone: root.thickness
                anchors {
                    top: side.piece.edge !== "bottom"
                    bottom: side.piece.edge !== "top"
                    left: side.piece.edge !== "right"
                    right: side.piece.edge !== "left"
                }
                implicitWidth: 1
                implicitHeight: 1
                color: "transparent"
                mask: Region {}
            }

            // The piece, against its edge: the far one the whole length of
            // it, a side between the bar's surface and the far piece's.
            PanelWindow {
                screen: root.outputScreen
                WlrLayershell.namespace: "quickshell:frame"
                WlrLayershell.layer: WlrLayer.Bottom
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                mask: Region {}
                anchors {
                    top: side.piece.edge !== "bottom"
                    bottom: side.piece.edge !== "top"
                    left: side.piece.edge !== "right"
                    right: side.piece.edge !== "left"
                }
                margins.top: root.edge === "top" ? side.piece.near : root.edge === "bottom" ? side.piece.far : 0
                margins.bottom: root.edge === "bottom" ? side.piece.near : root.edge === "top" ? side.piece.far : 0
                margins.left: root.edge === "left" ? side.piece.near : root.edge === "right" ? side.piece.far : 0
                margins.right: root.edge === "right" ? side.piece.near : root.edge === "left" ? side.piece.far : 0
                implicitWidth: side.across ? 1 : side.piece.thick
                implicitHeight: side.across ? side.piece.thick : 1

                FramePiece {
                    anchors.fill: parent
                    role: side.modelData
                    barEdge: root.edge
                }
            }
        }
    }
}
