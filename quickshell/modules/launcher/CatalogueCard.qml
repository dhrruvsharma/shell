pragma ComponentBehavior: Bound
import QtQuick
import qs.colors
import qs.services as Services

// One app's index card in the launcher's card catalogue
// (LauncherCatalogue): a ruled card standing in the open drawer, the card
// at the front read in full, those behind showing their top line and their
// tabs (staggered, as a catalogue's are), those flipped past leaning
// forward out of the way. Typed on it, as a library would: the call number
// (a Dewey class from the app's categories, the first letters of its
// name), the title, a summary, its form, subjects and shelf mark, the
// reading room for one that runs in a terminal, "see also" for its actions,
// and how often it's been borrowed. A card the search found under another
// heading (its command, what it is, a keyword) is a cross-reference card:
// "see" with its own coloured tab.
Item {
    id: card

    required property LauncherCatalogue scene
    required property var modelData
    required property int index

    readonly property var app: modelData
    readonly property bool cross: scene.isCross(app)
    // How far behind the front card it stands (negative: flipped past).
    readonly property real d: index - scene.position
    readonly property bool front: Math.abs(d) < 0.5
    readonly property real u: width / 620

    visible: d > -1.25 && d < scene.behind + 0.99
    x: scene.frontX
    y: scene.frontY - Math.max(0, d) * scene.rise
    width: scene.cardW
    height: scene.cardH
    z: 100 - d
    scale: 1 - Math.max(0, d) * 0.022
    transformOrigin: Item.Bottom
    opacity: d < 0 ? Math.max(0, 1 + d * 0.85) : Math.min(1, scene.behind + 0.99 - d)

    // Flipped past: leaning towards you about its foot.
    transform: Rotation {
        origin.x: card.width / 2
        origin.y: card.height
        axis.x: 1
        axis.y: 0
        axis.z: 0
        angle: card.d < 0 ? card.d * -78 : 0
    }

    readonly property color stock: scene.paperCards ? "#f2ecdf" : Colors.surface_container_high
    readonly property color ink: scene.paperCards ? "#1d1b17" : Colors.on_surface
    readonly property color rule: Colors.withAlpha(scene.accent, scene.paperCards ? 0.28 : 0.16)
    readonly property color redRule: Colors.withAlpha(scene.accent2, 0.7)
    readonly property real margin: Math.round(width * 0.17)
    readonly property real header: Math.round(46 * u)
    readonly property real lineH: Math.round(25 * u)

    // Drop shadow.
    Rectangle {
        x: 3
        y: 5
        width: parent.width
        height: parent.height
        radius: 5
        color: Qt.rgba(0, 0, 0, 0.35)
        visible: card.d < 2
    }

    // The tab, a third of the way along per card.
    Rectangle {
        readonly property real span: (card.width - 40) / 3
        x: 20 + (card.index % 3) * span
        y: -Math.round(20 * card.u)
        width: span - 12
        height: Math.round(26 * card.u)
        radius: 4
        color: card.cross ? Qt.tint(card.stock, Colors.withAlpha(card.scene.accent2, 0.35)) : card.stock
        border.width: 1
        border.color: Colors.withAlpha(card.ink, 0.15)

        Text {
            x: 8
            y: 2
            width: parent.width - 16
            text: card.cross ? "see · " + card.app.name : card.app.name
            elide: Text.ElideRight
            font.family: card.scene.uiFont
            font.pixelSize: Math.max(9, Math.round(11 * card.u))
            font.letterSpacing: 1
            font.capitalization: Font.AllUppercase
            color: Colors.withAlpha(card.ink, 0.7)
        }
    }

    Rectangle {
        id: stockFace
        anchors.fill: parent
        radius: 4
        color: card.stock
        border.width: 1
        border.color: Colors.withAlpha(card.ink, 0.18)
    }

    Loader {
        anchors.fill: parent
        active: card.visible && card.d < 3.5
        sourceComponent: face
    }

    // Shade on the cards further back.
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: -Math.round(20 * card.u)
        radius: 4
        color: "black"
        opacity: Math.min(0.5, Math.max(0, card.d) * 0.075)
        visible: opacity > 0
    }

    // The front card launches; one behind is flipped to.
    MouseArea {
        anchors.fill: parent
        anchors.topMargin: -Math.round(20 * card.u)
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (card.front)
                card.scene.borrow();
            else
                card.scene.flipTo(card.index);
        }
    }

    Component {
        id: face

        Item {
            // Rules: the red one under the heading, the margin, the blue
            // lines.
            Rectangle {
                y: card.header
                width: parent.width
                height: 1.5
                color: card.redRule
            }

            Rectangle {
                x: card.margin
                y: card.header
                width: 1
                height: parent.height - card.header
                color: Colors.withAlpha(card.scene.accent2, 0.3)
            }

            Repeater {
                model: Math.max(0, Math.floor((card.height - card.header - 18) / card.lineH))

                Rectangle {
                    required property int index
                    y: card.header + (index + 1) * card.lineH
                    width: card.width
                    height: 1
                    color: card.rule
                }
            }

            // Call number.
            Text {
                x: 10
                y: card.header + 6
                width: card.margin - 16
                text: card.scene.callNumber(card.app) + "\n" + card.scene.cutter(card.app)
                lineHeightMode: Text.FixedHeight
                lineHeight: card.lineH
                font.family: card.scene.monoFont
                font.pixelSize: Math.round(13 * card.u)
                color: Colors.withAlpha(card.ink, 0.75)
            }

            // Title.
            Text {
                x: card.margin + 10
                y: Math.round(8 * card.u)
                width: card.width - x - Math.round(96 * card.u)
                height: card.header - y - 4
                verticalAlignment: Text.AlignVCenter
                text: card.cross ? card.scene.settledQuery.trim() + "  —  see " + card.app.name : card.app.name
                // (behind, the tab says it)
                opacity: 1 - Math.max(0, Math.min(1, card.d * 2))
                elide: Text.ElideRight
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 14
                font.family: card.scene.displayFont
                font.pixelSize: Math.round(25 * card.u)
                font.weight: Font.DemiBold
                color: card.ink
            }

            // The bookplate.
            Rectangle {
                x: card.width - width - Math.round(14 * card.u)
                y: Math.round(8 * card.u)
                width: Math.round(70 * card.u)
                height: width
                color: Qt.darker(card.stock, 1.04)
                border.width: 1
                border.color: Colors.withAlpha(card.ink, 0.25)
                rotation: 2

                Image {
                    anchors.fill: parent
                    anchors.margins: 8
                    source: Services.AppRegistry.iconForDesktopIcon(card.app.icon)
                    sourceSize: Qt.size(128, 128)
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                    mipmap: true
                }
            }

            // The entry, typed line by line on the rules.
            Column {
                x: card.margin + 10
                y: card.header + 4
                width: card.width - x - Math.round(18 * card.u)

                Text {
                    width: parent.width
                    height: card.lineH * lineCount
                    text: card.app.comment || card.app.genericName || "—"
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    lineHeightMode: Text.FixedHeight
                    lineHeight: card.lineH
                    font.family: card.scene.monoFont
                    font.pixelSize: Math.round(13 * card.u)
                    color: card.ink
                }

                Repeater {
                    model: card.scene.entryLines(card.app)

                    Row {
                        id: line
                        required property var modelData
                        height: card.lineH
                        spacing: 10

                        Text {
                            width: Math.round(84 * card.u)
                            height: card.lineH
                            verticalAlignment: Text.AlignVCenter
                            text: line.modelData[0]
                            font.family: card.scene.monoFont
                            font.pixelSize: Math.round(12 * card.u)
                            font.capitalization: Font.SmallCaps
                            color: Colors.withAlpha(card.ink, 0.55)
                        }

                        Text {
                            width: card.width - card.margin - Math.round(140 * card.u)
                            height: card.lineH
                            verticalAlignment: Text.AlignVCenter
                            text: line.modelData[1]
                            elide: Text.ElideRight
                            font.family: card.scene.monoFont
                            font.pixelSize: Math.round(13 * card.u)
                            color: card.ink
                        }
                    }
                }

                // See also: the app's actions.
                Row {
                    visible: card.app.actions.length > 0
                    height: card.lineH
                    spacing: 10

                    Text {
                        width: Math.round(84 * card.u)
                        height: card.lineH
                        verticalAlignment: Text.AlignVCenter
                        text: "see also"
                        font.family: card.scene.monoFont
                        font.pixelSize: Math.round(12 * card.u)
                        font.capitalization: Font.SmallCaps
                        color: Colors.withAlpha(card.ink, 0.55)
                    }

                    Repeater {
                        model: card.app.actions.slice(0, 3)

                        Text {
                            id: seeAlso
                            required property var modelData
                            required property int index
                            readonly property bool chosen: card.front && card.scene.actionIndex === index
                            height: card.lineH
                            verticalAlignment: Text.AlignVCenter
                            text: modelData.name + (index < Math.min(3, card.app.actions.length) - 1 ? "  ·" : "")
                            font.family: card.scene.monoFont
                            font.pixelSize: Math.round(13 * card.u)
                            font.underline: chosen || seeMouse.containsMouse
                            font.weight: chosen ? Font.Bold : Font.Normal
                            color: chosen ? card.scene.accent2 : card.ink

                            MouseArea {
                                id: seeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: card.scene.launch(card.app, seeAlso.modelData)
                            }
                        }
                    }
                }
            }

            // The hole for the drawer's rod.
            Rectangle {
                x: (card.width - width) / 2
                y: card.height - Math.round(26 * card.u)
                width: Math.round(14 * card.u)
                height: width
                radius: width / 2
                color: Qt.darker(card.stock, 1.9)
            }

            // How often it's been borrowed, stamped.
            Rectangle {
                readonly property int times: Services.AppRegistry.launchCount(card.app)
                readonly property real last: Services.AppRegistry.lastLaunched(card.app)
                x: card.width - width - Math.round(18 * card.u)
                y: card.height - height - Math.round(16 * card.u)
                width: stampText.implicitWidth + 16
                height: stampText.implicitHeight + 8
                rotation: -4
                color: "transparent"
                radius: 3
                border.width: 1.5
                border.color: Colors.withAlpha(card.scene.accent2, times > 0 ? 0.75 : 0.35)

                Text {
                    id: stampText
                    anchors.centerIn: parent
                    text: parent.times > 0 ? "borrowed " + parent.times + "×  ·  last " + Qt.formatDate(new Date(parent.last), "d MMM") : "never borrowed"
                    font.family: card.scene.uiFont
                    font.pixelSize: Math.round(11 * card.u)
                    font.weight: Font.Bold
                    font.letterSpacing: 1.5
                    font.capitalization: Font.AllUppercase
                    color: Colors.withAlpha(card.scene.accent2, parent.times > 0 ? 0.85 : 0.45)
                }
            }

            // Stamped as it's taken out.
            Rectangle {
                id: taken
                readonly property bool on: card.front && card.scene.launching
                anchors.centerIn: parent
                width: takenText.implicitWidth + 36
                height: takenText.implicitHeight + 16
                rotation: -9
                radius: 6
                color: "transparent"
                border.width: 4
                border.color: card.scene.accent2
                opacity: on ? 0.9 : 0
                scale: on ? 1 : 1.7
                visible: opacity > 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: 140
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: 160
                        easing.type: Easing.OutBack
                    }
                }

                Text {
                    id: takenText
                    anchors.centerIn: parent
                    text: "Borrowed · " + Qt.formatDate(new Date(), "d MMM yyyy")
                    font.family: card.scene.uiFont
                    font.pixelSize: Math.round(30 * card.u)
                    font.weight: Font.Black
                    font.letterSpacing: 3
                    font.capitalization: Font.AllUppercase
                    color: card.scene.accent2
                }
            }
        }
    }
}
