pragma ComponentBehavior: Bound
import QtQuick
import qs.colors
import qs.services as Services

// Across Screens chapter (Omarchy test branch).
// Logical output rectangles, not raw physical mode resolutions. The
// figure is informational; display configuration stays in the compositor.
Item {
    id: figure

    property string focusKey: ""
    readonly property var home: Services.HomeOutput
    readonly property var displays: figure.home.outputs
        .filter(s => s && Number.isFinite(s.x) && Number.isFinite(s.y)
            && s.width > 0 && s.height > 0)
        .map(s => ({ name: s.name, x: s.x, y: s.y, w: s.width, h: s.height }))
    readonly property real minX: displays.length ? Math.min(...displays.map(s => s.x)) : 0
    readonly property real minY: displays.length ? Math.min(...displays.map(s => s.y)) : 0
    readonly property real spanX: displays.length ? Math.max(...displays.map(s => s.x + s.w)) - minX : 1
    readonly property real spanY: displays.length ? Math.max(...displays.map(s => s.y + s.h)) - minY : 1

    readonly property var triggers: [
        { name: "Launcher", edge: "Left", px: figure.home.edgeThickness("left", Services.BarLayout.atLeft && Services.BarLayout.shown) },
        // Configurable right-edge action (Omarchy test branch).
        { name: Services.Opening.rightActionLabel, edge: "Right",
            px: Services.Opening.rightAction === "disabled" ? 0
                : figure.home.edgeThickness("right", Services.BarLayout.atRight && Services.BarLayout.shown) },
        { name: "Notepad", edge: "Bottom", px: figure.home.edgeThickness("bottom", Services.BarLayout.atBottom && Services.BarLayout.shown) }
    ]

    Item {
        id: atlas
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: legend.top
        anchors.bottomMargin: 16
        clip: true

        readonly property real factor: Math.max(0, Math.min(1,
            (atlas.width - 24) / figure.spanX,
            (atlas.height - 24) / figure.spanY))

        Repeater {
            model: figure.displays

            Rectangle {
                id: display

                required property var modelData
                readonly property bool isHome: display.modelData.name === figure.home.name

                x: (atlas.width - figure.spanX * atlas.factor) / 2
                    + (modelData.x - figure.minX) * atlas.factor
                y: (atlas.height - figure.spanY * atlas.factor) / 2
                    + (modelData.y - figure.minY) * atlas.factor
                width: modelData.w * atlas.factor
                height: modelData.h * atlas.factor
                z: isHome ? 1 : 0
                clip: true
                radius: Math.min(BookStyle.b.radius ?? 4, 4)
                color: isHome ? Qt.tint(BookStyle.paper, Colors.withAlpha(BookStyle.accent, figure.focusKey === "home" ? 0.23 : 0.12)) : BookStyle.paper
                border.color: isHome ? BookStyle.accent : BookStyle.inkFaint
                border.width: isHome ? 3 : 1

                Column {
                    anchors.centerIn: parent
                    width: Math.max(0, parent.width - 12)
                    spacing: 3
                    visible: parent.width >= 45 && parent.height >= 28

                    BookText {
                        width: parent.width
                        text: display.modelData.name
                        font.family: BookStyle.ui
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: display.isHome ? BookStyle.accent : BookStyle.ink
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }

                    BookText {
                        width: parent.width
                        visible: display.height >= 62
                        text: display.modelData.w + " × " + display.modelData.h
                        font.pixelSize: 12
                        color: BookStyle.inkSoft
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }

                    BookText {
                        width: parent.width
                        visible: display.isHome && display.height >= 88
                        text: "Home"
                        font.family: BookStyle.ui
                        font.pixelSize: 12
                        color: BookStyle.accent
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }
                }
            }
        }

        BookText {
            anchors.centerIn: parent
            visible: figure.displays.length === 0
            text: "No connected display geometry"
            color: BookStyle.inkSoft
        }
    }

    Column {
        id: legend
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        spacing: 10

        BookText {
            width: parent.width
            text: figure.displays.length + (figure.displays.length === 1 ? " display" : " displays")
                + " · logical pixels"
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: BookStyle.bodySize - 1
            color: BookStyle.inkSoft
        }

        BookText {
            width: parent.width
            text: figure.home.name ? "Home: " + figure.home.name
                + (figure.home.usingFallback ? " (fallback)" : "") : "Home: unavailable"
            font.family: BookStyle.ui
            font.weight: Font.DemiBold
            color: BookStyle.accent
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }

        Rule {
            width: parent.width
        }

        BookText {
            width: parent.width
            text: "Edge trigger widths on the home display"
            horizontalAlignment: Text.AlignHCenter
            color: figure.focusKey === "edges" ? BookStyle.accent : BookStyle.ink
            font.weight: Font.DemiBold
        }

        Row {
            width: parent.width
            spacing: 8

            Repeater {
                model: figure.triggers

                Column {
                    id: edgeLegend
                    required property var modelData
                    width: Math.max(0, (legend.width - 16) / 3)
                    spacing: 4

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width - 6, 95)
                        height: 18
                        color: BookStyle.well
                        border.color: BookStyle.line

                        Rectangle {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: figure.home.name ? edgeLegend.modelData.px : 0
                            height: parent.height
                            color: BookStyle.accent
                        }
                    }

                    BookText {
                        width: parent.width
                        text: edgeLegend.modelData.name + " · " + edgeLegend.modelData.edge
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 12
                        elide: Text.ElideRight
                        color: BookStyle.inkSoft
                    }

                    BookText {
                        width: parent.width
                        text: figure.home.name ? edgeLegend.modelData.px + " px" : "—"
                        horizontalAlignment: Text.AlignHCenter
                        font.family: BookStyle.ui
                        color: BookStyle.accent
                    }
                }
            }
        }
    }
}
