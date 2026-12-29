import QtQuick
import qs.colors
import qs.components
import qs.modules.customizer

// What's stamped on an entry as it's copied: a carved seal, a wax one, a
// rubber stamp or a tick, whichever the theme keeps on its desk.
Item {
    id: seal

    readonly property string kind: ScrollStyle.make.seal ?? "tick"
    readonly property color tone: ScrollStyle.sealTone
    // Comes down on the paper.
    property real press: 0

    function stamp() {
        coming.restart();
    }

    width: seal.kind === "tag" ? word.implicitWidth + 20 : seal.kind === "wax" ? 38 : 34
    height: seal.kind === "tag" ? 26 : seal.kind === "wax" ? 38 : 34
    opacity: Math.min(1, seal.press * 2.2)
    scale: 1.7 - 0.7 * seal.press
    rotation: seal.kind === "tag" ? -7 : seal.kind === "wax" ? 0 : -4

    NumberAnimation {
        id: coming
        target: seal
        property: "press"
        from: 0
        to: 1
        duration: 150
        easing.type: Easing.InQuad
    }

    // Carved: the character left white in the vermilion.
    Rectangle {
        visible: seal.kind === "hanko"
        anchors.fill: parent
        radius: 5
        color: Colors.withAlpha(seal.tone, 0.93)

        Rectangle {
            anchors.fill: parent
            anchors.margins: 2.5
            radius: 3
            color: "transparent"
            border.width: 1
            border.color: Colors.withAlpha("#fff6ea", 0.75)
        }
    }

    // Wax, thick at the rim where it was pressed out.
    Rectangle {
        visible: seal.kind === "wax"
        anchors.fill: parent
        radius: width / 2
        color: Qt.darker(seal.tone, 1.35)

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: width / 2
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Qt.lighter(seal.tone, 1.35)
                }
                GradientStop {
                    position: 1
                    color: Qt.darker(seal.tone, 1.15)
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: 5
            radius: width / 2
            color: Qt.darker(seal.tone, 1.12)
            border.width: 1
            border.color: Qt.darker(seal.tone, 1.5)
        }
    }

    // A rubber stamp's frame.
    Rectangle {
        visible: seal.kind === "tag"
        anchors.fill: parent
        radius: 3
        color: Colors.withAlpha(BookStyle.paper, 0.8)
        border.width: 2
        border.color: seal.tone
    }

    Rectangle {
        visible: seal.kind === "tick"
        anchors.fill: parent
        radius: width / 2
        color: seal.tone
    }

    Text {
        id: word
        visible: seal.kind !== "tick"
        anchors.centerIn: parent
        text: ScrollStyle.make.stamp ?? ""
        textFormat: Text.PlainText
        font.family: seal.kind === "tag" ? BookStyle.ui : BookStyle.cjk
        font.pixelSize: seal.kind === "tag" ? 13 : seal.kind === "wax" ? 18 : BookStyle.themeId === "devaloka" ? 15 : 21
        font.weight: Font.Bold
        font.letterSpacing: seal.kind === "tag" ? 1.5 : 0
        color: seal.kind === "tag" ? seal.tone : seal.kind === "wax" ? Qt.lighter(seal.tone, 1.7) : "#fff6ea"
    }

    MaterialIcon {
        visible: seal.kind === "tick"
        anchors.centerIn: parent
        text: "󰄬"
        font.pixelSize: 20
        color: BookStyle.inkOn(seal.tone)
    }
}
