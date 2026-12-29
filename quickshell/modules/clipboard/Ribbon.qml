import QtQuick
import QtQuick.Shapes
import qs.colors
import qs.components
import qs.modules.customizer

// One of the strips of cloth hanging from the rod, as a hanging scroll's do
// (futai): a section of the clipboard. The one it's open at hangs longer,
// in colour.
Item {
    id: ribbon

    property string glyph: ""
    // Written rather than drawn, for a section with no glyph of its own.
    property string mark: ""
    property bool on: false
    readonly property bool hovered: area.containsMouse

    readonly property color tone: ribbon.on ? ScrollStyle.ribbonOn : ScrollStyle.ribbonOff
    readonly property color sign: BookStyle.contrast(ribbon.tone, "#16130f") > BookStyle.contrast(ribbon.tone, "#fbf8f3") ? "#16130f" : "#fbf8f3"
    // Cut to a swallowtail, this deep.
    readonly property real notch: 8

    signal clicked

    width: 28
    height: ribbon.on ? 60 : ribbon.hovered ? 48 : 42

    Behavior on height {
        NumberAnimation {
            duration: 340
            easing.type: Easing.OutBack
            easing.overshoot: 2.2
        }
    }

    // Its shadow on the cloth behind.
    Rectangle {
        x: 2
        width: parent.width
        height: parent.height - ribbon.notch + 2
        color: Colors.withAlpha("#000000", 0.22)
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Qt.darker(ribbon.tone, 1.35)
            strokeWidth: 1
            fillGradient: LinearGradient {
                x1: 0
                y1: 0
                x2: 0
                y2: ribbon.height
                GradientStop {
                    position: 0
                    color: Qt.darker(ribbon.tone, 1.75)
                }
                GradientStop {
                    position: 0.34
                    color: ribbon.tone
                }
                GradientStop {
                    position: 0.8
                    color: Qt.lighter(ribbon.tone, 1.07)
                }
                GradientStop {
                    position: 1
                    color: Qt.darker(ribbon.tone, 1.1)
                }
            }

            PathPolyline {
                path: {
                    const w = ribbon.width, h = ribbon.height;
                    return [Qt.point(0, 0), Qt.point(w, 0), Qt.point(w, h), Qt.point(w / 2, h - ribbon.notch), Qt.point(0, h), Qt.point(0, 0)];
                }
            }
        }
    }

    // Stitched down either side.
    Repeater {
        model: [2.5, ribbon.width - 3.5]

        Rectangle {
            required property real modelData
            x: modelData
            width: 1
            height: ribbon.height - ribbon.notch - 1
            color: Colors.withAlpha(ribbon.sign, ribbon.on ? 0.34 : 0.2)
        }
    }

    MaterialIcon {
        visible: ribbon.mark === ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: ribbon.height - ribbon.notch - 21
        text: ribbon.glyph
        font.pixelSize: 16
        color: ribbon.sign
        opacity: ribbon.on || ribbon.hovered ? 1 : 0.72
    }

    Text {
        visible: ribbon.mark !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: ribbon.height - ribbon.notch - 21
        text: ribbon.mark
        font.family: "Noto Sans CJK JP"
        font.pixelSize: 15
        font.weight: Font.Bold
        color: ribbon.sign
        opacity: ribbon.on || ribbon.hovered ? 1 : 0.72
    }

    MouseArea {
        id: area
        anchors.fill: parent
        anchors.leftMargin: -3
        anchors.rightMargin: -3
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: ribbon.clicked()
    }
}
