pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.colors
import qs.components
import qs.modules.lock

// One card of the wallpaper picker's carousel (the "carousel" design): the
// whole wallpaper, cut to the screen's shape, with rounded corners, a soft
// shadow, and its name and what it is along the foot. The card in front
// wears a ring in the accent; those further round the ring are darker.
// Wallpaper.qml places it on the ring and turns it in 3D.
Item {
    id: card

    property real u: 1
    // The texture (an Image, or the live preview's ShaderEffectSource),
    // and its width over its height.
    property var source
    property real sourceAspect: 16 / 9
    property bool ready: true
    // Screen pixels to one unit (the scale it's drawn at), for smooth edges.
    property real pixelScale: 1
    property real radius: 16 * u
    // 1 for the card in front.
    property real front: 0
    // Darkening (further round the ring), 0..1.
    property real dim: 0
    // How much of the caption, the frame and the shadow shows (they go as
    // the chosen card opens over the screen).
    property real dress: 1
    property color accent: Colors.primary
    property color fill: "#14161a"
    property string title
    property string meta
    property bool current: false
    property bool favourite: false
    // Under the pointer.
    readonly property bool hovered: mouse.containsMouse

    signal clicked
    signal doubleClicked

    RectangularShadow {
        anchors.fill: parent
        radius: card.radius
        offset.y: 14 * card.u
        blur: 34 * card.u
        spread: 2 * card.u
        color: Qt.rgba(0, 0, 0, 0.55)
        opacity: card.dress * (1 - 0.6 * card.dim)
        visible: opacity > 0.01
    }

    // Shown while the picture loads.
    Rectangle {
        anchors.fill: parent
        radius: card.radius
        antialiasing: true
        color: card.fill
        visible: !card.ready
    }

    CardPicture {
        anchors.fill: parent
        source: card.source
        sourceAspect: card.sourceAspect
        radius: card.radius
        pixelScale: card.pixelScale
        visible: card.ready
    }

    // Its name along the foot, over a shade.
    Rectangle {
        anchors.fill: parent
        radius: card.radius
        antialiasing: true
        opacity: card.dress
        visible: opacity > 0.01
        gradient: Gradient {
            GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0) }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.66) }
        }
    }

    Column {
        x: 18 * card.u
        y: card.height - height - 16 * card.u
        width: card.width - 36 * card.u
        spacing: 2 * card.u
        opacity: card.dress * (0.6 + 0.4 * card.front)
        visible: opacity > 0.01

        StyledText {
            width: parent.width
            text: card.title
            elide: Text.ElideRight
            font.pixelSize: 17 * card.u
            font.weight: Font.Bold
            color: "white"
        }

        StyledText {
            width: parent.width
            text: card.meta
            elide: Text.ElideRight
            font.pixelSize: 11 * card.u
            color: Colors.withAlpha("white", 0.72)
        }
    }

    // The wallpaper on screen now; a favourite.
    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 12 * card.u
        spacing: 6 * card.u
        opacity: card.dress
        visible: opacity > 0.01 && (card.current || card.favourite)

        Glyph {
            visible: card.favourite
            text: "favorite"
            filled: true
            font.pixelSize: 18 * card.u
            color: "white"
        }

        Glyph {
            visible: card.current
            text: "check_circle"
            filled: true
            font.pixelSize: 18 * card.u
            color: card.accent
        }
    }

    // Further round the ring: darker.
    Rectangle {
        anchors.fill: parent
        radius: card.radius
        antialiasing: true
        color: "black"
        opacity: card.dim
        visible: opacity > 0.01
    }

    // The frame: a hairline, the accent on the card in front.
    Rectangle {
        anchors.fill: parent
        anchors.margins: -border.width / 2
        radius: card.radius + border.width / 2
        antialiasing: true
        color: "transparent"
        opacity: card.dress
        visible: opacity > 0.01
        border.width: (1 + 1.4 * card.front) * card.u
        border.color: card.front > 0.01 ? Qt.tint(Colors.withAlpha("white", 0.22), Colors.withAlpha(card.accent, 0.95 * card.front))
            : Colors.withAlpha("white", card.hovered ? 0.4 : 0.18)
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: card.clicked()
        onDoubleClicked: card.doubleClicked()
    }
}
