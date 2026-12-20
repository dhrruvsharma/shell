pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.colors
import qs.modules.lock
import qs.services as Services

// The plate for how things open: your screen, small, with the bar on its
// edge and the places things open from marked and named round it (the
// launcher's left edge, the Notepad's bottom edge, the selected right-edge action, the
// bar's widgets), each with how it opens. Pointing at one on the facing
// page plays it: a pointer goes there and it opens, on hover or on a click.
Item {
    id: fig

    // launcher | notes | github | bar, or "" for none.
    property string pointing: ""

    readonly property real sw: 380
    readonly property real sh: 238
    readonly property real k: fig.sw / 1920
    readonly property real sx: (fig.width - fig.sw) / 2
    readonly property real sy: 64
    readonly property string edge: Services.BarLayout.edge
    readonly property real barT: 10
    // Configurable right-edge action (Omarchy test branch).
    readonly property bool rightEnabled: Services.Opening.rightAction !== "disabled"
    readonly property string rightAction: Services.Opening.rightAction

    function modeOf(t) {
        // Notepad edge trigger (Omarchy test branch).
        if (Services.BarLayout.shown && ((t === "notes" && Services.BarLayout.atBottom)
                || (t === "github" && Services.BarLayout.atRight)
                || (t === "launcher" && Services.BarLayout.atLeft)))
            return "click";
        return Services.Opening.mode(t === "bar" ? "system" : t);
    }

    // Where each thing opens from, on the little screen.
    function spot(t) {
        const b = fig.barT;
        if (t === "launcher")
            return Qt.point(1, fig.sh - (Services.BarLayout.atBottom ? b : 0) - 600 * fig.k / 2);
        if (t === "notes")
            return Qt.point(fig.sw / 2, fig.sh - 1);
        if (t === "github")
            return Qt.point(fig.sw - 1, fig.sh - (Services.BarLayout.atBottom ? b : 0) - 500 * fig.k / 2);
        // a widget near the middle of the bar
        return Services.BarLayout.vertical ? Qt.point(Services.BarLayout.atLeft ? b / 2 : fig.sw - b / 2, fig.sh * 0.3)
            : Qt.point(fig.sw * 0.36, Services.BarLayout.atBottom ? fig.sh - b / 2 : b / 2);
    }

    // ── The screen ───────────────────────────────────────────────────────────
    Item {
        id: screen
        x: fig.sx
        y: fig.sy
        width: fig.sw
        height: fig.sh

        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            radius: 8
            color: Qt.darker(BookStyle.cover, 1.2)
        }

        Item {
            anchors.fill: parent
            clip: true

            Image {
                anchors.fill: parent
                source: "file://" + Quickshell.env("HOME") + "/.cache/current_wallpaper"
                sourceSize: Qt.size(760, 476)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: 0.8
            }

            // Framed, the frame round the rest of the screen, as thick for
            // the bar drawn here as it is for the bar, its inner corners
            // the theme's.
            Shape {
                id: frame

                readonly property real t: Services.StripShape.frame > 0 ? Math.max(2, Math.round(Services.StripShape.frame * fig.barT / Services.BarLayout.size)) : 0
                readonly property real r: Services.StripShape.style.r * fig.barT / Services.BarLayout.size

                anchors.fill: parent
                visible: frame.t > 0
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: Colors.withAlpha(Colors.background, 0.9)
                    fillRule: ShapePath.OddEvenFill
                    strokeColor: "transparent"
                    strokeWidth: 0

                    PathSvg {
                        path: {
                            if (frame.t <= 0)
                                return "";
                            const S = Services.StripShape, k = S.style.fillet, e = fig.edge, w = fig.sw, h = fig.sh;
                            const x0 = e === "left" ? fig.barT : frame.t, y0 = e === "top" ? fig.barT : frame.t;
                            const x1 = w - (e === "right" ? fig.barT : frame.t), y1 = h - (e === "bottom" ? fig.barT : frame.t);
                            const r = Math.min(frame.r, (x1 - x0) / 2, (y1 - y0) / 2);
                            // The screen but the bar's own room, less what's
                            // inside the frame.
                            const ox0 = e === "left" ? fig.barT : 0, oy0 = e === "top" ? fig.barT : 0;
                            const ox1 = w - (e === "right" ? fig.barT : 0), oy1 = h - (e === "bottom" ? fig.barT : 0);
                            return "M " + ox0 + " " + oy0 + " L " + ox1 + " " + oy0 + " L " + ox1 + " " + oy1 + " L " + ox0 + " " + oy1 + " Z"
                                + " M " + (x0 + r) + " " + y0 + " L " + (x1 - r) + " " + y0
                                + S.turn(k, { x: x1 - r, y: y0 }, { x: x1, y: y0 }, { x: x1, y: y0 + r }) + " L " + x1 + " " + (y1 - r)
                                + S.turn(k, { x: x1, y: y1 - r }, { x: x1, y: y1 }, { x: x1 - r, y: y1 }) + " L " + (x0 + r) + " " + y1
                                + S.turn(k, { x: x0 + r, y: y1 }, { x: x0, y: y1 }, { x: x0, y: y1 - r }) + " L " + x0 + " " + (y0 + r)
                                + S.turn(k, { x: x0, y: y0 + r }, { x: x0, y: y0 }, { x: x0 + r, y: y0 }) + " Z";
                        }
                    }
                }
            }

            // The bar on its edge, with a few widgets on it: floating, a
            // pill clear of the edge and in from its sides.
            Rectangle {
                id: bar

                readonly property bool floating: Services.BarSettings.floating
                readonly property real lift: bar.floating ? 2 : 0
                readonly property real side: bar.floating ? Math.max(3, Services.BarSettings.inset * fig.k) : 0

                x: Services.BarLayout.vertical ? (Services.BarLayout.atRight ? fig.sw - fig.barT : bar.lift) : bar.side
                y: Services.BarLayout.vertical ? bar.side : Services.BarLayout.atBottom ? fig.sh - fig.barT : bar.lift
                width: Services.BarLayout.vertical ? fig.barT - bar.lift : fig.sw - 2 * bar.side
                height: Services.BarLayout.vertical ? fig.sh - 2 * bar.side : fig.barT - bar.lift
                radius: bar.floating ? Services.DesktopTheme.radius(Services.DesktopTheme.look, Math.min(width, height) / 2, Math.min(width, height)) : 0
                color: Colors.withAlpha(Colors.background, 0.9)
                // (Framed, one surface with the frame.)
                border.width: frame.visible ? 0 : 1
                border.color: Colors.withAlpha(Colors.on_surface, 0.25)

                Repeater {
                    model: 7

                    Rectangle {
                        required property int index
                        readonly property real at: [0.06, 0.13, 0.2, 0.36, 0.72, 0.8, 0.88][index]
                        readonly property bool lit: index === 3 && fig.pointing === "bar"
                        // A pill, or as one surface a line of text on it.
                        readonly property real thick: Services.BarLayout.vertical ? bar.width : bar.height
                        readonly property real across: Services.BarSettings.flat && !lit ? 3 : thick - 4
                        x: Services.BarLayout.vertical ? (thick - across) / 2 : bar.width * at
                        y: Services.BarLayout.vertical ? bar.height * at : (thick - across) / 2
                        width: Services.BarLayout.vertical ? across : (index === 3 ? 30 : 18)
                        height: Services.BarLayout.vertical ? (index === 3 ? 30 : 18) : across
                        radius: Services.BarSettings.flat && !lit ? across / 2 : 3
                        color: lit ? BookStyle.accent : Services.BarSettings.flat ? Colors.withAlpha(Services.BarSettings.ink, 0.6) : Services.BarSettings.pill
                    }
                }
            }

            // The edge strips, lit when they're pointed at.
            Repeater {
                model: ["launcher", "notes", "github"]

                Rectangle {
                    required property string modelData
                    readonly property bool lit: fig.pointing === modelData
                    visible: modelData !== "github" || fig.rightEnabled
                    readonly property real len: ({ launcher: 600, notes: 900, github: 500 })[modelData] * fig.k
                    readonly property real foot: Services.BarLayout.atBottom ? fig.barT : 0
                    x: modelData === "launcher" ? 0 : modelData === "github" ? fig.sw - 4 : (fig.sw - len) / 2
                    y: modelData === "notes" ? fig.sh - 4 : fig.sh - foot - len
                    width: modelData === "notes" ? len : 4
                    height: modelData === "notes" ? 4 : len
                    color: lit ? BookStyle.accent : Colors.withAlpha("#ffffff", 0.55)
                }
            }

            // What opens, while it's being shown.
            Rectangle {
                id: opened
                readonly property string t: fig.pointing
                visible: fig.shown > 0.01 && fig.pointing !== ""
                    && (t !== "github" || fig.rightEnabled)
                color: Colors.withAlpha(Colors.surface_container, 0.92)
                border.width: 1
                border.color: BookStyle.accent
                radius: 6
                x: t === "launcher" ? -width * (1 - fig.shown) : t === "github" ? fig.sw - width * fig.shown : t === "notes" ? (fig.sw - width) / 2 : fig.sw * 0.3
                y: t === "notes" ? (fig.sh - height) / 2 : t === "bar" ? (Services.BarLayout.atBottom ? fig.sh - fig.barT - height * fig.shown : fig.barT) : t === "launcher" ? fig.sh * 0.18 : fig.sh - height - (Services.BarLayout.atBottom ? fig.barT : 0)
                width: t === "launcher" ? 120 : t === "notes" ? 1040 * fig.k : t === "github" ? 850 * fig.k : 96
                height: t === "launcher" ? fig.sh * 0.64 : t === "notes" ? 760 * fig.k : t === "github" ? 500 * fig.k : 70 * fig.shown
                opacity: t === "notes" ? fig.shown : 1
                scale: t === "notes" ? 0.94 + 0.06 * fig.shown : 1

                BookText {
                    visible: opened.t === "github"
                    anchors.centerIn: parent
                    width: opened.width - 12
                    text: Services.Opening.rightActionLabel
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    font.pixelSize: 11
                    color: Colors.on_surface
                }

                // A schematic of the existing centred Notepad board.
                Column {
                    id: notepadPreview
                    visible: opened.t === "notes"
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 6

                    BookText {
                        text: "Notepad"
                        font.family: BookStyle.ui
                        font.pixelSize: 11
                        color: Colors.on_surface
                        font.weight: Font.DemiBold
                    }

                    Rectangle {
                        width: parent.width
                        height: 11
                        radius: 3
                        color: Colors.surface_container_high
                    }

                    Row {
                        width: parent.width
                        spacing: 5

                        Repeater {
                            model: 3

                            Rectangle {
                                width: (notepadPreview.width - 10) / 3
                                height: 52
                                radius: 4
                                color: Colors.surface_container_high
                                border.width: 1
                                border.color: Colors.withAlpha(Colors.on_surface, 0.12)

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 5

                                    Repeater {
                                        model: 3

                                        Rectangle {
                                            width: parent.width * 0.82
                                            height: 2
                                            radius: 1
                                            color: Colors.withAlpha(Colors.on_surface, 0.38)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // A click lands.
            Rectangle {
                x: fig.cx - width / 2
                y: fig.cy - height / 2
                width: 34 * fig.ripple
                height: width
                radius: width / 2
                color: "transparent"
                border.width: 2
                border.color: BookStyle.accent
                opacity: 1 - fig.ripple
                visible: fig.ripple > 0.01 && fig.ripple < 0.99
            }

            // The pointer.
            Shape {
                x: fig.cx - 2
                y: fig.cy - 1
                width: 16
                height: 22
                visible: fig.pointing !== "" && fig.pointer > 0.01
                opacity: fig.pointer
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "#ffffff"
                    strokeColor: "#111111"
                    strokeWidth: 1.2
                    joinStyle: ShapePath.RoundJoin

                    PathPolyline {
                        path: [Qt.point(0, 0), Qt.point(0, 17), Qt.point(4.5, 13), Qt.point(7.5, 20), Qt.point(10.5, 18.6), Qt.point(7.6, 12), Qt.point(13, 12), Qt.point(0, 0)]
                    }
                }
            }
        }
    }

    // ── Names round it ───────────────────────────────────────────────────────
    Callout {
        target: "bar"
        side: "top"
        name: "The bar's panels"
        x: screen.x + fig.sw * 0.36 - width / 2
        y: 0
        lineFromX: fig.sw * 0.36 + 15
        lineFromY: Services.BarLayout.atBottom ? fig.sh - fig.barT / 2 : fig.barT / 2
    }

    Callout {
        target: "launcher"
        side: "left"
        name: "The launcher"
        x: 0
        y: screen.y + fig.sh * 0.55
        width: fig.sx - 14
        alignRight: true
        lineFromX: 2
        lineFromY: fig.sh - (Services.BarLayout.atBottom ? fig.barT : 0) - 300 * fig.k
    }

    Callout {
        target: "github"
        side: "right"
        name: Services.Opening.rightActionLabel
        x: screen.x + fig.sw + 14
        y: screen.y + fig.sh * 0.55
        width: fig.sx - 14
        lineFromX: fig.sw - 2
        lineFromY: fig.sh - (Services.BarLayout.atBottom ? fig.barT : 0) - 250 * fig.k
    }

    Callout {
        target: "notes"
        side: "bottom"
        name: "The Notepad"
        x: screen.x + fig.sw / 2 - width / 2
        y: screen.y + fig.sh + 26
        lineFromX: fig.sw / 2
        lineFromY: fig.sh
    }

    // A name with how it opens, and a leader line to where.
    component Callout: Item {
        id: callout

        property string target: ""
        property string name: ""
        // Which side of the screen it stands on.
        property string side: "top"
        property bool alignRight: false
        property real lineFromX: 0
        property real lineFromY: 0
        readonly property bool lit: fig.pointing === callout.target
        readonly property bool hover: fig.modeOf(callout.target) === "hover"

        width: Math.max(nameText.implicitWidth, how.implicitWidth)
        height: nameText.height + how.height + 2

        // The leader line, from the name to where it opens from.
        readonly property point to: Qt.point(screen.x + callout.lineFromX - callout.x, screen.y + callout.lineFromY - callout.y)
        readonly property point from: callout.side === "top" ? Qt.point(callout.width / 2, callout.height + 2)
            : callout.side === "bottom" ? Qt.point(callout.width / 2, -3)
            : callout.side === "left" ? Qt.point(callout.width + 4, callout.height / 2) : Qt.point(-4, callout.height / 2)

        Shape {
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: callout.lit ? BookStyle.accent : BookStyle.inkFaint
                strokeWidth: 1
                fillColor: "transparent"
                strokeStyle: ShapePath.DashLine
                dashPattern: [3, 3]
                startX: callout.from.x
                startY: callout.from.y

                PathLine {
                    x: callout.to.x
                    y: callout.to.y
                }
            }
        }

        Rectangle {
            x: callout.to.x - 3
            y: callout.to.y - 3
            width: 6
            height: 6
            radius: 3
            color: callout.lit ? BookStyle.accent : BookStyle.inkSoft
        }

        Column {
            anchors.left: callout.alignRight ? undefined : parent.left
            anchors.right: callout.alignRight ? parent.right : undefined
            spacing: 2

            BookText {
                id: nameText
                anchors.right: callout.alignRight ? parent.right : undefined
                text: callout.name
                width: callout.target === "github" ? Math.max(1, callout.width) : implicitWidth
                wrapMode: Text.WordWrap
                font.family: BookStyle.ui
                font.pixelSize: 13
                font.weight: Font.DemiBold
                font.capitalization: BookStyle.labelCaps
                color: callout.lit ? BookStyle.accent : BookStyle.ink
            }

            Row {
                id: how
                visible: callout.target !== "github" || fig.rightEnabled
                anchors.right: callout.alignRight ? parent.right : undefined
                spacing: 4

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: callout.hover ? "arrow_selector_tool" : "ads_click"
                    font.pixelSize: 14
                    color: callout.lit ? BookStyle.accent : BookStyle.inkSoft
                }

                BookText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: callout.hover ? "on hover" : "on a click"
                    font.pixelSize: 12
                    font.italic: true
                    color: callout.lit ? BookStyle.accent : BookStyle.inkSoft
                }
            }
        }
    }

    // ── The demonstration ────────────────────────────────────────────────────
    property real cx: fig.sw / 2
    property real cy: fig.sh / 2
    property real pointer: 0
    property real ripple: 0
    property real shown: 0
    property real tx: 0
    property real ty: 0
    property bool clicks: false

    onPointingChanged: fig.play()
    onRightActionChanged: if (fig.pointing === "github") Qt.callLater(() => fig.play())
    Component.onCompleted: fig.play()

    function play() {
        demo.stop();
        fig.shown = 0;
        fig.ripple = 0;
        if (!fig.pointing || (fig.pointing === "github" && !fig.rightEnabled)) {
            fig.pointer = 0;
            return;
        }
        const p = fig.spot(fig.pointing);
        fig.tx = Math.max(2, Math.min(fig.sw - 14, p.x - (fig.pointing === "github" ? 8 : 0)));
        fig.ty = Math.max(2, Math.min(fig.sh - 18, p.y - (fig.pointing === "notes" ? 16 : 0)));
        fig.clicks = fig.modeOf(fig.pointing) === "click";
        fig.cx = fig.sw * 0.5;
        fig.cy = fig.sh * 0.5;
        demo.restart();
    }

    SequentialAnimation {
        id: demo
        loops: Animation.Infinite

        NumberAnimation { target: fig; property: "pointer"; to: 1; duration: 160 }
        ParallelAnimation {
            NumberAnimation { target: fig; property: "cx"; to: fig.tx; duration: 700; easing.type: Easing.InOutCubic }
            NumberAnimation { target: fig; property: "cy"; to: fig.ty; duration: 700; easing.type: Easing.InOutCubic }
        }
        PauseAnimation { duration: fig.clicks ? 220 : 120 }
        NumberAnimation { target: fig; property: "ripple"; from: 0; to: fig.clicks ? 1 : 0; duration: fig.clicks ? 380 : 1 }
        NumberAnimation { target: fig; property: "shown"; to: 1; duration: 320; easing.type: Easing.OutCubic }
        PauseAnimation { duration: 1100 }
        // Away again: a peek closes behind it; persistent panels stay, then the demonstration resets.
        ParallelAnimation {
            NumberAnimation { target: fig; property: "cx"; to: fig.sw * 0.5; duration: 600; easing.type: Easing.InOutCubic }
            NumberAnimation { target: fig; property: "cy"; to: fig.sh * 0.42; duration: 600; easing.type: Easing.InOutCubic }
        }
        PauseAnimation { duration: fig.pointing === "notes" || fig.pointing === "launcher" || (fig.pointing === "github" && fig.rightAction !== "github") || fig.clicks || !Services.Opening.closeOnLeave ? 700 : Math.min(900, Services.Opening.closeDelay) }
        NumberAnimation { target: fig; property: "shown"; to: 0; duration: 260; easing.type: Easing.InCubic }
        NumberAnimation { target: fig; property: "pointer"; to: 0; duration: 200 }
        PauseAnimation { duration: 500 }
    }
}
