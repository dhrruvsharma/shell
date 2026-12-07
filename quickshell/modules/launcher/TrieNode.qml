pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.colors
import qs.modules.lock
import qs.services as Services
import "AppTrie.js" as AppTrie

// One branch of the launcher's tree (LauncherTrie) and what's at its end:
// a fork (its knot), a bud (a branch not opened yet: its knot, how many
// apps and the first few of them), or an app (its icon and name; the
// chosen one blooms, with what it is and its actions). The branch carries
// its letters just before its end, and grows out of its parent when it
// comes, withers and droops when the query rules it out.
Item {
    id: node

    required property LauncherTrie scene
    required property string nkey
    required property string kind
    required property string path
    required property string label
    required property int depth
    required property real nx
    required property real ny
    required property real px
    required property real py
    required property real wn
    required property bool lit
    required property bool sel
    required property string appId
    required property int count
    required property string icons
    required property bool graft
    required property bool gone

    readonly property var app: appId ? scene.trie.byId[appId] ?? null : null
    readonly property bool isApp: kind === "leaf"
    readonly property bool isBud: kind === "bud"
    readonly property string style: scene.branchStyle
    readonly property color ink: scene.light

    // Where it is, gliding as the tree is laid out again.
    property real ax: nx
    property real ay: ny
    property real apx: px
    property real apy: py

    Behavior on ax {
        NumberAnimation {
            duration: 280
            easing.type: Easing.OutCubic
        }
    }
    Behavior on ay {
        NumberAnimation {
            duration: 280
            easing.type: Easing.OutCubic
        }
    }
    Behavior on apx {
        NumberAnimation {
            duration: 280
            easing.type: Easing.OutCubic
        }
    }
    Behavior on apy {
        NumberAnimation {
            duration: 280
            easing.type: Easing.OutCubic
        }
    }

    // 0 → 1 as the branch grows out of its parent, then what's at its end
    // opens.
    property real grow: 0
    property real bloom: 0
    // Withering: 1 → 0 and a droop.
    property real life: gone ? 0 : 1
    readonly property real droop: (1 - life) * 16

    Behavior on life {
        NumberAnimation {
            duration: 260
            easing.type: Easing.InCubic
        }
    }

    Component.onCompleted: growIn.start()

    SequentialAnimation {
        id: growIn
        PauseAnimation {
            duration: Math.min(4, node.depth - 1) * 55
        }
        NumberAnimation {
            target: node
            property: "grow"
            to: 1
            duration: 240
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: node
            property: "bloom"
            to: 1
            duration: 160
            easing.type: Easing.OutCubic
        }
    }

    anchors.fill: parent
    // Fading out towards the top and bottom of the screen, where the rows
    // that don't fit run off.
    readonly property real edgeFade: Math.max(0, Math.min(1, (ay - scene.freeT - 40) / 110, (scene.freeT + scene.freeH - 70 - ay) / 110))
    opacity: life * (lit ? Math.max(0.35, edgeFade) : edgeFade)
    z: lit ? 2 : 1

    readonly property real stroke: (lit ? 1.4 : 1) * (1.1 + 3.4 * Math.sqrt(wn))
    readonly property color branchColor: lit ? scene.accent : graft ? Colors.withAlpha(ink, 0.35) : Colors.withAlpha(ink, 0.2 + 0.5 * Math.sqrt(wn))

    // ── The branch ───────────────────────────────────────────────────────────

    Item {
        id: edgeBox
        readonly property real pad: 8
        readonly property real x0: Math.min(node.apx, node.ax)
        readonly property real y0: Math.min(node.apy, node.ay + node.droop) - pad
        x: x0
        y: y0
        width: Math.max(0, node.ax - x0 + 2) * node.grow
        height: Math.abs(node.ay + node.droop - node.apy) + 2 * pad
        clip: true

        Shape {
            width: Math.max(1, node.ax - edgeBox.x0 + 2)
            height: parent.height
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: node.branchColor
                strokeWidth: node.stroke
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: node.graft ? ShapePath.DashLine : ShapePath.SolidLine
                dashPattern: [3, 3]

                PathSvg {
                    path: AppTrie.branch(node.style, node.apx - edgeBox.x0, node.apy - edgeBox.y0, node.ax - edgeBox.x0, node.ay + node.droop - edgeBox.y0)
                }
            }
        }
    }

    // The branch's letters, just before its end.
    Text {
        id: letters
        readonly property real room: Math.max(20, node.ax - node.apx - 16)
        visible: node.label.length > 0
        x: node.ax - 8 - Math.min(implicitWidth, room)
        y: node.ay + node.droop - height - Math.max(2, node.stroke / 2 + 1)
        width: Math.min(implicitWidth, room)
        opacity: node.grow
        text: node.label.replace(/ /g, " · ")
        elide: Text.ElideLeft
        font.family: node.style === "circuit" ? node.scene.monoFont : node.scene.displayFont
        font.pixelSize: node.isApp ? 14 : 18
        font.weight: node.lit ? Font.DemiBold : Font.Normal
        font.italic: node.style === "chart" && node.isApp
        color: node.lit ? node.scene.accent : Colors.withAlpha(node.ink, node.isApp ? 0.5 : 0.8)
    }

    // ── The knot at a fork or a bud ──────────────────────────────────────────

    Item {
        visible: !node.isApp
        x: node.ax
        y: node.ay + node.droop
        opacity: node.grow
        scale: knotMouse.containsMouse ? 1.4 : 1

        Behavior on scale {
            NumberAnimation {
                duration: 120
            }
        }

        // a round knot, a pad on a board, a box in a family tree
        Rectangle {
            visible: node.style !== "constellation"
            readonly property real s: node.isBud ? 11 : 8
            x: -s / 2
            y: -s / 2
            width: s
            height: s
            rotation: node.style === "circuit" ? 45 : 0
            radius: node.style === "organic" ? s / 2 : 0
            color: node.isBud ? "transparent" : node.branchColor
            border.width: node.isBud ? 1.6 : 0
            border.color: node.lit ? node.scene.accent : Colors.withAlpha(node.ink, 0.75)
            antialiasing: true
        }

        // a star
        Text {
            visible: node.style === "constellation"
            anchors.centerIn: parent
            text: node.isBud ? "✧" : "✦"
            font.pixelSize: node.isBud ? 17 : 13
            color: node.lit ? node.scene.accent : Colors.withAlpha(node.ink, 0.85)
        }

        MouseArea {
            id: knotMouse
            x: -14
            y: -14
            width: 28
            height: 28
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: node.open()
        }
    }

    function open() {
        scene.setQuery(path);
    }

    // ── A bud: how many, and the first of them ───────────────────────────────

    Row {
        visible: node.isBud
        x: node.ax + 14
        y: node.ay + node.droop - height / 2
        spacing: 6
        opacity: node.bloom

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: node.count
            font.family: node.scene.uiFont
            font.pixelSize: 13
            color: node.sel ? node.scene.accent : Colors.withAlpha(node.ink, 0.6)
        }

        Repeater {
            model: node.isBud ? node.icons.split("\n") : []

            Image {
                required property string modelData
                readonly property var a: node.scene.trie.byId[modelData]
                width: 24
                height: 24
                opacity: node.sel ? 1 : 0.7
                source: a ? Services.AppRegistry.iconForDesktopIcon(a.icon) : ""
                sourceSize: Qt.size(40, 40)
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                mipmap: true
            }
        }

        Text {
            visible: node.count > 3
            anchors.verticalCenter: parent.verticalCenter
            text: "…"
            font.pixelSize: 13
            color: Colors.withAlpha(node.ink, 0.5)
        }
    }

    // A bud is opened by a click anywhere on it.
    MouseArea {
        visible: node.isBud
        x: node.ax - 10
        y: node.ay + node.droop - 17
        width: 170
        height: 34
        cursorShape: Qt.PointingHandCursor
        onClicked: node.open()
    }

    // A ring round the chosen bud.
    Rectangle {
        visible: node.isBud && node.sel
        x: node.ax - 9
        y: node.ay + node.droop - 17
        width: 150
        height: 34
        radius: 17
        color: Colors.withAlpha(node.scene.accent, 0.12)
        border.width: 1
        border.color: Colors.withAlpha(node.scene.accent, 0.6)
        z: -1
    }

    // ── An app ───────────────────────────────────────────────────────────────

    Item {
        id: fruit
        visible: node.isApp && node.app !== null
        x: node.ax + 8
        y: node.ay + node.droop - iconSize / 2
        width: 560
        height: column.height
        opacity: node.bloom

        property real iconSize: node.sel ? 48 : 30
        readonly property bool hovered: appMouse.containsMouse

        Behavior on iconSize {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        Image {
            id: icon
            width: fruit.iconSize
            height: fruit.iconSize
            source: node.app ? Services.AppRegistry.iconForDesktopIcon(node.app.icon) : ""
            sourceSize: Qt.size(96, 96)
            asynchronous: true
            fillMode: Image.PreserveAspectFit
            mipmap: true
            scale: node.sel && node.scene.launching ? 1.35 : fruit.hovered ? 1.12 : 1

            Behavior on scale {
                NumberAnimation {
                    duration: 160
                    easing.type: Easing.OutBack
                }
            }

            // Runs in a terminal.
            Rectangle {
                visible: node.app !== null && node.app.terminal
                x: parent.width - width * 0.75
                y: parent.height - height * 0.75
                width: Math.round(parent.width * 0.42)
                height: width
                radius: width * 0.3
                color: Colors.surface_container_highest
                border.width: 1
                border.color: node.scene.accent

                Glyph {
                    anchors.centerIn: parent
                    text: "terminal"
                    font.pixelSize: Math.round(parent.width * 0.7)
                    color: node.scene.accent
                }
            }
        }

        Column {
            id: column
            x: icon.width + 12
            width: fruit.width - x
            spacing: 4

            Text {
                width: parent.width
                height: fruit.iconSize
                verticalAlignment: Text.AlignVCenter
                text: node.app ? node.app.name : ""
                elide: Text.ElideRight
                font.family: node.sel ? node.scene.displayFont : node.scene.bodyFont
                font.pixelSize: node.sel ? 27 : 17
                font.weight: node.sel ? Font.DemiBold : Font.Normal
                color: node.sel || fruit.hovered ? node.ink : Colors.withAlpha(node.ink, 0.78)
            }

            Text {
                visible: node.sel && text.length > 0
                width: parent.width
                text: node.app ? node.app.comment || node.app.genericName : ""
                elide: Text.ElideRight
                font.family: node.scene.bodyFont
                font.pixelSize: 13
                color: Colors.withAlpha(node.ink, 0.62)
            }

            Flow {
                visible: node.sel && (node.scene.actions.length > 0 || node.app !== null && node.app.terminal)
                width: parent.width
                spacing: 6

                Text {
                    visible: node.app !== null && node.app.terminal
                    height: 24
                    verticalAlignment: Text.AlignVCenter
                    text: "in " + Services.AppRegistry.terminal.replace(/^.*\//, "") + "   "
                    font.family: node.scene.monoFont
                    font.pixelSize: 12
                    color: Colors.withAlpha(node.scene.accent, 0.9)
                }

                Repeater {
                    model: node.sel ? node.scene.actions : []

                    Rectangle {
                        id: chip
                        required property var modelData
                        required property int index
                        readonly property bool chosen: node.scene.actionIndex === index
                        width: chipText.implicitWidth + 18
                        height: 24
                        radius: 12
                        color: chosen ? Colors.withAlpha(node.scene.accent, 0.3) : chipMouse.containsMouse ? Colors.withAlpha(node.ink, 0.14) : Colors.withAlpha(node.ink, 0.07)
                        border.width: 1
                        border.color: chosen ? node.scene.accent : Colors.withAlpha(node.ink, 0.18)

                        Text {
                            id: chipText
                            anchors.centerIn: parent
                            text: chip.modelData.name
                            font.family: node.scene.bodyFont
                            font.pixelSize: 12
                            color: chip.chosen ? node.ink : Colors.withAlpha(node.ink, 0.8)
                        }

                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: node.scene.launch(node.app, chip.modelData)
                        }
                    }
                }
            }
        }

        // The icon and name launch it.
        MouseArea {
            id: appMouse
            width: icon.width + 12 + Math.min(column.width, 320)
            height: fruit.iconSize
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: node.scene.launch(node.app)
        }
    }
}
