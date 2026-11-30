pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.colors
import qs.services as Services

Item {
    id: root

    property int alignment: 0
    property int radius: 50
    property color color: Colors.background
    // The far corners' radius (the flares keep `radius`), for a popout
    // attached along a whole edge (alignments 0, 2, 4, 6).
    property real cornerRadius: root.radius
    // The bubble even in the square themes, which otherwise get a box.
    property bool alwaysBubble: false
    // The content's inset from each side: the radius by default, which
    // clears the flares and the bar the popout hangs from.
    property real leftPadding: root.radius
    property real rightPadding: root.radius
    property real topPadding: root.radius
    property real bottomPadding: root.radius

    // A panel hanging from the bar names itself here (its key in
    // services/StripShape's joints): while the bar is one strip, or
    // floating, it comes out of it as a drawer of the strip's own colour,
    // joined to it through the theme's fillets (components/StripDrawer),
    // instead of a bubble or a box.
    property string fromBar: ""
    readonly property bool joined: root.fromBar !== "" && Services.StripShape.active

    default property alias content: contentWrapper.data

    // Keeps the content inside the bubble while it grows/shrinks. This used to
    // be a 16x MSAA layer (twice, nested with BubbleShape's), which reallocated
    // two multisampled offscreen buffers on every frame of an open/close
    // animation. A clip is just a scissor rect; the shape antialiases itself.
    clip: true

    readonly property real _halfW: root.width * 0.5
    readonly property real _halfH: root.height * 0.5
    readonly property real _thirdH: root.height / 3
    readonly property real _r: root.radius
    readonly property real _r2: root.radius * 2
    readonly property real _clampedRW: Math.min(root._r, root._halfW)
    readonly property real _clampedRH: Math.min(root._r, root._halfH)
    readonly property real _clampedRH3: Math.min(root._r, root._thirdH)
    readonly property real _c: Math.max(1, root.cornerRadius)
    readonly property real _cornerW: Math.min(root._c, root._halfW)
    readonly property real _cornerH: Math.min(root._c, root._halfH)

    // Square desktop themes (HUD, Mainframe, Cave Abode, Neon Noir) swap the
    // bubble for a box in their style. Round themes keep the bubble.
    readonly property bool themed: !root.alwaysBubble && Services.DesktopTheme.controlRadius >= 0
    // The bubble's body runs the full depth of the popout and is inset by
    // the radius only at the ends of the edge(s) it's attached to (where the
    // flares are); the box covers exactly that.
    readonly property bool _insetLeft: [0, 4, 1, 3].includes(root.alignment)
    readonly property bool _insetRight: [0, 4, 5, 7].includes(root.alignment)
    readonly property bool _insetTop: [2, 6, 3, 5].includes(root.alignment)
    readonly property bool _insetBottom: [2, 6, 1, 7].includes(root.alignment)

    // Out of the strip: its body between the room kept at the ends along
    // the bar (where the strip's fillets go), and, in a corner, the room
    // below it for the fillet into the screen's side (out of the floating
    // pill, as far in from the screen's side as the pill's end is; framed,
    // against the frame's side, joined to it by that fillet).
    Loader {
        anchors.fill: parent
        active: root.joined
        sourceComponent: StripDrawer {
            key: root.fromBar
            atEnd: root.alignment % 2 === 1
            start: root.radius
            stop: root.alignment % 2 === 1 ? Services.StripShape.cornerInset : root.radius
            foot: root.alignment % 2 === 1 ? root.radius : 0
        }
    }

    Rectangle {
        visible: root.themed && !root.joined
        x: root._insetLeft ? root.radius : 0
        y: root._insetTop ? root.radius : 0
        width: root.width - x - (root._insetRight ? root.radius : 0)
        height: root.height - y - (root._insetBottom ? root.radius : 0)
        radius: Services.DesktopTheme.panelRadius(root.radius)
        color: root.color

        PanelDecor {
            radius: parent.radius
        }
    }

    Loader {
        anchors.fill: parent
        asynchronous: true
        visible: !root.themed && !root.joined

        sourceComponent: {
            const shapes = [attachedTop, attachedTopRight, attachedRight, attachedBottomRight, attachedBottom, attachedBottomLeft, attachedLeft, attachedTopLeft];
            return root.alignment >= 0 && root.alignment < 8 ? shapes[root.alignment] : null;
        }
    }

    Item {
        id: contentWrapper
        anchors.fill: parent
        anchors.leftMargin: root.leftPadding
        anchors.rightMargin: root.rightPadding
        anchors.topMargin: root.topPadding
        anchors.bottomMargin: root.bottomPadding
    }

    component BubbleShape: Shape {
        anchors.fill: parent
        // The curve renderer antialiases edges in its shader, so no MSAA
        // layer is needed for smooth corners.
        preferredRendererType: Shape.CurveRenderer

        default property alias pathElements: shapePath.pathElements

        ShapePath {
            id: shapePath
            fillColor: root.color
            // This outline thing still isn't ready yet.. [very unstable like rendering issues].
            strokeColor: Colors.background
            strokeWidth: -1
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
        }
    }

    Component {
        id: attachedTop
        BubbleShape {
            id: topShape
            PathMove {
                x: 0
                y: 0
            }
            PathArc {
                x: root._r
                y: root._clampedRH
                radiusX: root._r
                radiusY: root._clampedRH
            }
            PathLine {
                x: root._r
                y: topShape.height - root._cornerH
            }
            PathArc {
                x: root._r + root._c
                y: topShape.height
                radiusX: root._c
                radiusY: root._cornerH
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: topShape.width - root._r - root._c
                y: topShape.height
            }
            PathArc {
                x: topShape.width - root._r
                y: topShape.height - root._cornerH
                radiusX: root._c
                radiusY: root._cornerH
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: topShape.width - root._r
                y: root._clampedRH
            }
            PathArc {
                x: topShape.width
                y: 0
                radiusX: root._r
                radiusY: root._clampedRH
            }
            PathLine {
                x: 0
                y: 0
            }
        }
    }

    Component {
        id: attachedTopRight
        BubbleShape {
            id: topRightShape
            PathMove {
                x: 0
                y: 0
            }
            PathArc {
                x: root._r
                y: root._clampedRH3
                radiusX: root._r
                radiusY: root._clampedRH3
            }
            PathLine {
                x: root._r
                y: Math.max(topRightShape.height - root._r2, root._thirdH)
            }
            PathArc {
                x: root._r2
                y: Math.max(topRightShape.height - root._r, 2 * root._thirdH)
                radiusX: root._r
                radiusY: root._clampedRH3
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: topRightShape.width - root._r
                y: Math.max(topRightShape.height - root._r, 2 * root._thirdH)
            }
            PathArc {
                x: topRightShape.width
                y: topRightShape.height
                radiusX: root._r
                radiusY: root._clampedRH3
            }
            PathLine {
                x: topRightShape.width
                y: 0
            }
            PathLine {
                x: 0
                y: 0
            }
        }
    }

    Component {
        id: attachedRight
        BubbleShape {
            id: rightShape
            PathMove {
                x: rightShape.width
                y: rightShape.height
            }
            PathArc {
                x: Math.max(rightShape.width - root._r, root._halfW)
                y: rightShape.height - root._r
                radiusX: root._clampedRW
                radiusY: root._r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root._cornerW
                y: rightShape.height - root._r
            }
            PathArc {
                x: 0
                y: rightShape.height - root._r - root._c
                radiusX: root._cornerW
                radiusY: root._c
            }
            PathLine {
                x: 0
                y: root._r + root._c
            }
            PathArc {
                x: root._cornerW
                y: root._r
                radiusX: root._cornerW
                radiusY: root._c
            }
            PathLine {
                x: Math.max(rightShape.width - root._r, root._halfW)
                y: root._r
            }
            PathArc {
                x: rightShape.width
                y: 0
                radiusX: root._clampedRW
                radiusY: root._r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: rightShape.width
                y: rightShape.height
            }
        }
    }

    Component {
        id: attachedBottomRight
        BubbleShape {
            id: bottomRightShape
            PathMove {
                x: 0
                y: bottomRightShape.height
            }
            PathArc {
                x: root._r
                y: Math.max(bottomRightShape.height - root._r, 2 * root._thirdH)
                radiusX: root._r
                radiusY: root._clampedRH3
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root._r
                y: root._r2
            }
            PathArc {
                x: root._r2
                y: root._r
                radiusX: root._r
                radiusY: root._clampedRH3
            }
            PathLine {
                x: bottomRightShape.width - root._r
                y: root._r
            }
            PathArc {
                x: bottomRightShape.width
                y: 0
                radiusX: root._r
                radiusY: root._clampedRH3
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: bottomRightShape.width
                y: bottomRightShape.height
            }
            PathLine {
                x: 0
                y: bottomRightShape.height
            }
        }
    }

    Component {
        id: attachedBottom
        BubbleShape {
            id: bottomShape
            PathMove {
                x: 0
                y: bottomShape.height
            }
            PathArc {
                x: root._r
                y: Math.max(bottomShape.height - root._r, root._halfH)
                radiusX: root._r
                radiusY: root._clampedRH
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root._r
                y: root._cornerH
            }
            PathArc {
                x: root._r + root._c
                y: 0
                radiusX: root._c
                radiusY: root._cornerH
            }
            PathLine {
                x: bottomShape.width - root._r - root._c
                y: 0
            }
            PathArc {
                x: bottomShape.width - root._r
                y: root._cornerH
                radiusX: root._c
                radiusY: root._cornerH
            }
            PathLine {
                x: bottomShape.width - root._r
                y: Math.max(bottomShape.height - root._r, root._halfH)
            }
            PathArc {
                x: bottomShape.width
                y: bottomShape.height
                radiusX: root._r
                radiusY: root._clampedRH
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: 0
                y: bottomShape.height
            }
        }
    }

    Component {
        id: attachedBottomLeft
        BubbleShape {
            id: bottomLeftShape
            PathMove {
                x: bottomLeftShape.width
                y: bottomLeftShape.height
            }
            PathArc {
                x: bottomLeftShape.width - root._r
                y: Math.max(bottomLeftShape.height - root._r, 2 * root._thirdH)
                radiusX: root._r
                radiusY: root._clampedRH3
            }
            PathLine {
                x: bottomLeftShape.width - root._r
                y: root._r2
            }
            PathArc {
                x: bottomLeftShape.width - root._r2
                y: root._r
                radiusX: root._r
                radiusY: root._clampedRH3
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root._r
                y: root._r
            }
            PathArc {
                x: 0
                y: 0
                radiusX: root._r
                radiusY: root._clampedRH3
            }
            PathLine {
                x: 0
                y: bottomLeftShape.height
            }
            PathLine {
                x: bottomLeftShape.width
                y: bottomLeftShape.height
            }
        }
    }

    Component {
        id: attachedLeft
        BubbleShape {
            id: leftShape
            PathMove {
                x: 0
                y: 0
            }
            PathArc {
                x: root._clampedRW
                y: root._r
                radiusX: root._clampedRW
                radiusY: root._r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: leftShape.width - root._cornerW
                y: root._r
            }
            PathArc {
                x: leftShape.width
                y: root._r + root._c
                radiusX: root._cornerW
                radiusY: root._c
            }
            PathLine {
                x: leftShape.width
                y: leftShape.height - root._r - root._c
            }
            PathArc {
                x: leftShape.width - root._cornerW
                y: leftShape.height - root._r
                radiusX: root._cornerW
                radiusY: root._c
            }
            PathLine {
                x: root._clampedRW
                y: leftShape.height - root._r
            }
            PathArc {
                x: 0
                y: leftShape.height
                radiusX: root._clampedRW
                radiusY: root._r
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: 0
                y: 0
            }
        }
    }

    Component {
        id: attachedTopLeft
        BubbleShape {
            id: topLeftShape
            PathMove {
                x: topLeftShape.width
                y: 0
            }
            PathArc {
                x: topLeftShape.width - root._r
                y: root._clampedRH3
                radiusX: root._r
                radiusY: root._clampedRH3
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: topLeftShape.width - root._r
                y: Math.max(topLeftShape.height - root._r2, root._thirdH)
            }
            PathArc {
                x: topLeftShape.width - root._r2
                y: Math.max(topLeftShape.height - root._r, 2 * root._thirdH)
                radiusX: root._r
                radiusY: root._clampedRH3
            }
            PathLine {
                x: root._r
                y: Math.max(topLeftShape.height - root._r, 2 * root._thirdH)
            }
            PathArc {
                x: 0
                y: topLeftShape.height
                radiusX: root._r
                radiusY: root._clampedRH3
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: 0
                y: 0
            }
            PathLine {
                x: topLeftShape.width
                y: 0
            }
        }
    }
}