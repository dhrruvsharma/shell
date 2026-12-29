import QtQuick
import qs.colors
import qs.modules.customizer

// The paper band round the roll: how much the section holds, and what's
// known of the entry chosen, or how to copy it.
Item {
    id: label

    property string count: ""
    property string text: ""
    property real rollR: 14
    readonly property real most: 344

    width: Math.min(label.most, words.x + words.implicitWidth + 13)
    height: Math.min(2 * label.rollR - 3, 21)
    visible: label.count !== ""

    Behavior on width {
        NumberAnimation {
            duration: 220
            easing.type: Easing.OutCubic
        }
    }

    // Lit as the roll it's round.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.darker(BookStyle.paper, 1.12)
            }
            GradientStop {
                position: 0.3
                color: Qt.lighter(BookStyle.paper, BookStyle.lightPaper ? 1.03 : 1.35)
            }
            GradientStop {
                position: 1
                color: Qt.darker(BookStyle.paper, 1.3)
            }
        }
    }
    Repeater {
        model: 2

        Rectangle {
            required property int index
            x: index === 0 ? 3 : label.width - 4
            width: 1
            height: label.height
            color: BookStyle.accent
            opacity: 0.55
        }
    }

    BookText {
        id: number
        x: 13
        anchors.verticalCenter: parent.verticalCenter
        text: label.count
        font.family: BookStyle.ui
        font.pixelSize: BookStyle.bodySize - 2
        lineHeight: 1
        color: BookStyle.accent
    }

    BookText {
        id: words
        x: number.x + number.implicitWidth + 12
        width: Math.min(implicitWidth, label.width - x - 11)
        anchors.verticalCenter: parent.verticalCenter
        text: label.text
        font.family: BookStyle.ui
        font.pixelSize: BookStyle.bodySize - 2
        lineHeight: 1
        elide: Text.ElideRight
        color: Colors.withAlpha(BookStyle.ink, 0.8)
    }
}
