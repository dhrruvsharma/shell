pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.colors
import qs.components
import qs.modules.lock
import qs.modules.lock.themes.newspaper
import qs.modules.lock.themes.wasteland
import qs.services as Services

// The body of a desktop widget in the look of a desktop theme (WidgetStyle):
// a Material card, a chamfered HUD panel, a console box with its title on a
// tab, a glass pane, nothing at all (text shadow only), a paper slip with a
// seal, a cut-corner neon panel, a pebble of washi mended with gold, black
// lacquer in a stepped gold rule, a leaded lancet window, a newspaper
// clipping, a plate of scrap with its name on masking tape, an enamelled
// plate in a graduated brass rim, the dark glass face of a deep-sea
// instrument, a lacquered temple plaque bordered like a sari, a war
// banner hung from its crossbar, black lacquer with the title brushed
// over a swash of crimson ink, or a leaf of black vellum in a rule of bone
// with briar grown in over its corners. Children stack in a Column under the title;
// set their text in `ink`.
Item {
    id: frame

    property string themeId
    property string title
    // Character on the Cave Abode seal.
    property string seal: "印"
    property real spacing: 10
    default property alias content: body.data

    readonly property var st: WidgetStyle.of(themeId)
    readonly property color accent: WidgetStyle.accent(themeId)
    // What text is set in: the scheme's, or printer's ink on newsprint.
    readonly property color ink: WidgetStyle.ink(themeId)
    readonly property bool isConsole: st.frame === "console"
    readonly property bool hasTitle: title.length > 0 && !isConsole
    readonly property bool centredTitle: st.frame === "gilt" || st.frame === "lancet" || st.frame === "brass" || st.frame === "patta" || st.frame === "banner"
    // Room above the console box for its title tab, which straddles the top
    // edge: a widget's surface ends at its frame, so it would be cut off.
    readonly property real tabRoom: isConsole && title.length > 0 ? 10 : 0
    // The lancet's pointed head, the heavy rule over a clipping's kicker
    // and a banner's crossbar, all above the title; a banner's swallowtail
    // below everything.
    readonly property real archRise: Math.min(66, width * 0.18)
    readonly property real headRoom: st.frame === "lancet" ? archRise * 0.62 : st.frame === "clipping" ? 8 : st.frame === "banner" ? 6 : 0
    readonly property real footRoom: st.frame === "banner" ? 24 : 0

    // Broadsheet's clippings: each its own sheet of newsprint (Newsprint),
    // cut, curled and aged after its title, so it keeps its character from
    // one session to the next; hosts can set any of it. A desktop widget
    // (`desk`) is taped up, and keeps room round itself inside its bounds
    // for what the paper draws past its edge (its shadow, a ragged cut, the
    // tape), which the widget's small surface would cut off.
    property bool desk: false
    readonly property bool paper: st.frame === "clipping"
    readonly property real room: desk && paper ? Press.bleed : 0
    property real paperSeed: {
        let h = 17;
        for (let i = 0; i < title.length; i++)
            h = (h * 31 + title.charCodeAt(i)) % 7919;
        return h / 79.19;
    }
    property int paperTape: desk ? 1 + Math.floor(paperDraw(1) * 3.999) : 0
    property real paperLift: desk ? 0.45 + 0.5 * paperDraw(2) : 0.3
    // A corner the tape leaves free.
    property int paperLiftCorner: paperTape === 3 ? (paperDraw(3) < 0.5 ? 1 : 2) : paperTape === 4 ? (paperDraw(3) < 0.5 ? 0 : 3) : (paperDraw(3) < 0.5 ? 2 : 3)
    property real paperFoldX: -1
    property real paperFoldY: -1
    // Now and then torn out instead, down one side or along the foot.
    property vector4d paperTorn: desk && paperDraw(4) > 0.55 ? (paperDraw(5) < 0.5 ? Qt.vector4d(0, 0, 1, 0) : Qt.vector4d(0, 0, 0, 1)) : Qt.vector4d(0, 0, 0, 0)
    property real paperAge: 0.25 + 0.4 * paperDraw(6)
    // Whether the paper's ink, light and tape (NewsprintInk) go over the
    // body; a host that sets its print outside the frame puts its own over
    // that, over `sheet`.
    property bool inkOver: body.children.length > 0
    readonly property Item sheet: paper ? frameLoader.item : null

    // This sheet's k-th draw, 0..1.
    function paperDraw(k) {
        const x = Math.sin(paperSeed * 12.9898 + k * 78.233) * 43758.5453;
        return x - Math.floor(x);
    }

    implicitWidth: body.implicitWidth + st.pad * 2 + room * 2
    implicitHeight: tabRoom + headRoom + body.implicitHeight + st.pad * 2 + footRoom + (hasTitle ? titleText.implicitHeight + frame.spacing : 0) + room * 2

    // Legibility for frameless widgets straight on the wallpaper.
    layer.enabled: st.frame === "bare"
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: "black"
        shadowOpacity: 0.45
        shadowBlur: 0.7
        blurMax: 24
        shadowHorizontalOffset: 0
        shadowVerticalOffset: 1
    }

    // Only the theme's own frame is built: every frame at once, all but one
    // hidden, cost hundreds of items (and a shader or two) per widget.
    Loader {
        id: frameLoader
        anchors.fill: parent
        anchors.margins: frame.room
        sourceComponent: ({
            card: cardFrame,
            chamfer: chamferFrame,
            console: consoleFrame,
            glass: glassFrame,
            scroll: scrollFrame,
            neon: neonFrame,
            washi: washiFrame,
            gilt: giltFrame,
            lancet: lancetFrame,
            clipping: clippingFrame,
            scrap: scrapFrame,
            brass: brassFrame,
            instrument: instrumentFrame,
            patta: pattaFrame,
            banner: bannerFrame,
            sumi: sumiFrame,
            codex: codexFrame
        })[frame.st.frame] ?? null
    }

    Component {
        id: cardFrame

        Item {
            Rectangle {
                anchors.fill: parent
                radius: 22
                color: Colors.withAlpha(Colors.surface_container, 0.86)
                border.width: 1
                border.color: Colors.withAlpha(Colors.outline_variant, 0.5)
            }
        }
    }

    Component {
        id: chamferFrame

        Item {
            HudFrame {
                cut: 14
                fill: Colors.withAlpha(Colors.background, 0.68)
                stroke: Colors.withAlpha(frame.accent, 0.35)
                tickColor: frame.accent
            }
        }
    }

    Component {
        id: consoleFrame

        Item {
            Rectangle {
                anchors.fill: parent
                anchors.topMargin: frame.tabRoom
                color: Colors.withAlpha(Colors.background, 0.8)
                border.width: 1
                border.color: Colors.withAlpha(frame.accent, 0.45)

                Rectangle {
                    x: 16
                    y: -10
                    visible: frame.title.length > 0
                    width: tabText.implicitWidth + 18
                    height: 20
                    color: Colors.background
                    border.width: 1
                    border.color: Colors.withAlpha(frame.accent, 0.45)

                    Text {
                        id: tabText
                        anchors.centerIn: parent
                        text: frame.title
                        font.family: frame.st.mono
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: frame.accent
                    }
                }
            }
        }
    }

    Component {
        id: glassFrame

        Item {
            Rectangle {
                anchors.fill: parent
                radius: 28
                color: Colors.withAlpha(Colors.background, 0.46)
                border.width: 1
                border.color: Colors.withAlpha(frame.accent, 0.3)
            }
        }
    }

    Component {
        id: scrollFrame

        Item {
            Rectangle {
                anchors.fill: parent
                radius: 4
                color: Colors.withAlpha(Colors.surface_container, 0.8)
                border.width: 1
                border.color: Colors.withAlpha(frame.accent, 0.55)

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: 2
                    color: "transparent"
                    border.width: 1
                    border.color: Colors.withAlpha(frame.accent, 0.22)
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    width: 22
                    height: 22
                    radius: 3
                    rotation: -4
                    color: frame.accent

                    Text {
                        anchors.centerIn: parent
                        text: frame.seal
                        font.family: frame.st.cjk ?? frame.st.font
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        color: Colors.on_tertiary
                    }
                }
            }
        }
    }

    Component {
        id: neonFrame

        Item {
            // Neon Noir: a dark panel with a cut corner, a neon hairline and a tab.
            NeonFrame {
                cut: 18
                fill: Colors.withAlpha(Qt.tint(Colors.background, "#59000000"), 0.8)
                stroke: frame.accent
                edge: Services.DesktopTheme.accent2Of(frame.themeId)
                glow: 0.7
            }

            Rectangle {
                x: 1
                y: frame.st.pad - 2
                width: 3
                height: 24
                color: frame.accent
            }

            // Neon Noir's title splits like a bad signal: a ghost in the other neon.
            Text {
                x: titleText.x + 1.5
                y: titleText.y
                visible: frame.hasTitle
                text: titleText.text
                font: titleText.font
                color: Colors.withAlpha(frame.accent, 0.55)
            }
        }
    }

    Component {
        id: washiFrame

        Item {
            // Wabi-sabi: washi on a pebble, with a crack mended in gold running in
            // from the rim.
            Rectangle {
                anchors.fill: parent
                radius: 20
                topLeftRadius: radius * Services.DesktopTheme.pebbleCorners[0]
                topRightRadius: radius * Services.DesktopTheme.pebbleCorners[1]
                bottomRightRadius: radius * Services.DesktopTheme.pebbleCorners[2]
                bottomLeftRadius: radius * Services.DesktopTheme.pebbleCorners[3]
                color: Colors.withAlpha(Qt.tint(Colors.surface_container, "#1ad9b88c"), 0.82)
                border.width: 1
                border.color: Colors.withAlpha(frame.accent, 0.3)

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#c9a24f"
                        strokeWidth: 1.7
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        startX: frame.width * 0.66
                        startY: 0
                        PathLine { x: frame.width * 0.66 + 5; y: 6 }
                        PathLine { x: frame.width * 0.66 + 3; y: 11 }
                        PathLine { x: frame.width * 0.66 + 11; y: 16 }
                        PathLine { x: frame.width * 0.66 + 9; y: 21 }
                        PathLine { x: frame.width * 0.66 + 14; y: 26 }
                    }

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#c9a24f"
                        strokeWidth: 1.2
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        startX: frame.width * 0.66 + 11
                        startY: 16
                        PathLine { x: frame.width * 0.66 + 19; y: 15 }
                        PathLine { x: frame.width * 0.66 + 23; y: 19 }
                    }
                }
            }
        }
    }

    Component {
        id: giltFrame

        Item {
            // Art Deco: black lacquer in a double gold rule stepped at the corners,
            // the title centred between two short rules.
            DecoFrame {
                cut: 7
                steps: 2
                fill: Colors.withAlpha("#0d0b08", 0.84)
                stroke: frame.accent
                gap: 5
                innerStroke: Colors.withAlpha(frame.accent, 0.35)
            }

            Repeater {
                model: frame.hasTitle ? 2 : 0

                Rectangle {
                    required property int index
                    x: index === 0 ? titleText.x - width - 10 : titleText.x + titleText.width + 10
                    y: Math.round(titleText.y + titleText.height / 2 - 1)
                    width: 26
                    height: 1
                    color: frame.accent
                }
            }
        }
    }

    Component {
        id: lancetFrame

        Item {
            // Cathedral: a lancet window of dark stone, its lead line doubled inside
            // with a line of the theme's glass.
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: Colors.withAlpha("#141210", 0.86)
                    strokeColor: "#060505"
                    strokeWidth: 3
                    joinStyle: ShapePath.RoundJoin

                    PathPolyline {
                        path: ThemeShapes.arch(1.5, 1.5, frame.width - 3, frame.height - 3, frame.archRise)
                    }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Colors.withAlpha(frame.accent, 0.75)
                    strokeWidth: 1.2
                    joinStyle: ShapePath.RoundJoin

                    PathPolyline {
                        path: ThemeShapes.arch(5.5, 5.5, frame.width - 11, frame.height - 11, frame.archRise - 3)
                    }
                }
            }
        }
    }

    Component {
        id: clippingFrame

        // Broadsheet: a clipping of newsprint, its title a kicker under a
        // heavy rule.
        Newsprint {
            seed: frame.paperSeed
            age: frame.paperAge
            tape: frame.paperTape
            lift: frame.paperLift
            liftCorner: frame.paperLiftCorner
            foldX: frame.paperFoldX
            foldY: frame.paperFoldY
            torn: frame.paperTorn

            Rectangle {
                visible: frame.hasTitle
                x: frame.st.pad
                y: frame.st.pad
                width: parent.width - frame.st.pad * 2
                height: 3
                color: frame.ink
            }
        }
    }

    Component {
        id: scrapFrame

        Item {
            // Wasteland: a plate of scrap, its name on a strip of masking tape.
            ScrapPlate {
                anchors.fill: parent
                seed: frame.title.length * 1.7 + 0.3
                rust: 0.5
                fill: 0.9
            }

            Rectangle {
                visible: frame.hasTitle
                x: titleText.x - 9
                y: titleText.y - 3
                width: titleText.implicitWidth + 18
                height: titleText.implicitHeight + 5
                rotation: -1.5
                color: Waste.tape
                opacity: 0.95
            }
        }
    }

    Component {
        id: brassFrame

        Item {
            // Observatory: night-blue enamel in an engraved brass rim, graduated
            // along its head like an instrument's limb, the title between two stars.
            Rectangle {
                anchors.fill: parent
                radius: 12
                color: Colors.withAlpha(Qt.tint("#0a0e19", Colors.withAlpha(Services.DesktopTheme.accent2Of(frame.themeId), 0.14)), 0.86)
                border.width: 1
                border.color: frame.accent

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: 8
                    color: "transparent"
                    border.width: 1
                    border.color: Colors.withAlpha(frame.accent, 0.35)
                }

                ScaleTicks {
                    x: 20
                    y: 6
                    width: parent.width - 40
                    height: 6
                    step: 5
                    major: 6
                    minorLength: 2.5
                    majorLength: 5
                    color: Colors.withAlpha(frame.accent, 0.5)
                }
            }

            Repeater {
                model: frame.hasTitle ? 2 : 0

                Text {
                    required property int index
                    x: index === 0 ? titleText.x - width - 9 : titleText.x + titleText.width + 9
                    y: titleText.y + (titleText.height - height) / 2
                    text: "✶"
                    font.pixelSize: 11
                    color: frame.accent
                }
            }
        }
    }

    Component {
        id: instrumentFrame

        Item {
            // Abyss: the dark glass face of a deep-sea instrument, a lume hairline
            // round it, light catching along its top, a ping spreading into one
            // corner and a lit lamp beside the title.
            Rectangle {
                anchors.fill: parent
                radius: 18
                color: Colors.withAlpha(Qt.tint("#06151b", Colors.withAlpha(frame.accent, 0.06)), 0.86)
                border.width: 1
                border.color: Colors.withAlpha(Services.DesktopTheme.accent2Of(frame.themeId), 0.38)

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: 17
                    gradient: Gradient {
                        GradientStop { position: 0; color: Colors.withAlpha("#dff6f4", 0.07) }
                        GradientStop { position: 0.3; color: "transparent" }
                    }
                }

                PingArcs {
                    anchors.fill: parent
                    cx: width - 18
                    cy: 18
                    gap: 5.5
                    color: Colors.withAlpha(Services.DesktopTheme.accent2Of(frame.themeId), 0.55)
                }
            }

            Rectangle {
                visible: frame.hasTitle
                x: frame.st.pad
                y: titleText.y + (titleText.height - height) / 2
                width: 7
                height: 7
                radius: 3.5
                color: Services.DesktopTheme.accent2Of(frame.themeId)

                Rectangle {
                    anchors.centerIn: parent
                    width: 15
                    height: 15
                    radius: 7.5
                    color: Colors.withAlpha(Services.DesktopTheme.accent2Of(frame.themeId), 0.22)
                }
            }
        }
    }

    Component {
        id: pattaFrame

        Item {
            // Devaloka: lac lacquered nearly black in a gold rim lined inside,
            // temple borders hanging from the head and standing along the foot, and
            // the title set between the double dandas that close a verse.
            Rectangle {
                anchors.fill: parent
                radius: 8
                color: Colors.withAlpha(Qt.tint("#170a08", Colors.withAlpha(Services.DesktopTheme.accent2Of(frame.themeId), 0.1)), 0.86)
                border.width: 1
                border.color: frame.accent

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: 5
                    color: "transparent"
                    border.width: 1
                    border.color: Colors.withAlpha(frame.accent, 0.3)
                }

                TempleBorder {
                    x: 14
                    y: 6
                    width: parent.width - 28
                    height: 4
                    step: 6
                    down: true
                    rule: 0
                    color: Colors.withAlpha(frame.accent, 0.5)
                }

                TempleBorder {
                    x: 14
                    y: parent.height - 10
                    width: parent.width - 28
                    height: 4
                    step: 6
                    rule: 0
                    color: Colors.withAlpha(frame.accent, 0.32)
                }
            }

            Repeater {
                model: frame.hasTitle ? 2 : 0

                Text {
                    required property int index
                    x: index === 0 ? titleText.x - width - 9 : titleText.x + titleText.width + 9
                    y: titleText.y + (titleText.height - height) / 2
                    text: "॥"
                    font.family: frame.st.display
                    font.pixelSize: 17
                    color: frame.accent
                }
            }
        }
    }

    Component {
        id: bannerFrame

        Item {
            // Siege: a war banner on its crossbar, of the tincture dyed deep, an
            // embroidered border of argent round it, its foot cut in a swallowtail
            // and the title stitched between two pairs of crossed swords.
            Item {
                id: banner
                anchors.fill: parent

                readonly property color cloth: Qt.hsla(Math.max(0, frame.accent.hslHue), 0.4, 0.12, 0.9)
                readonly property color thread: Services.DesktopTheme.accent2Of(frame.themeId)

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: Colors.withAlpha("black", 0.6)
                        strokeWidth: 1
                        joinStyle: ShapePath.MiterJoin
                        fillGradient: LinearGradient {
                            x1: 0
                            y1: 0
                            x2: banner.width
                            y2: 0
                            GradientStop { position: 0; color: Qt.lighter(banner.cloth, 1.25) }
                            GradientStop { position: 0.45; color: banner.cloth }
                            GradientStop { position: 1; color: Qt.darker(banner.cloth, 1.3) }
                        }

                        PathPolyline {
                            path: ThemeShapes.banner(4, 4, banner.width - 8, banner.height - 4, frame.footRoom, 1)
                        }
                    }

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Colors.withAlpha(banner.thread, 0.5)
                        strokeWidth: 1.2
                        joinStyle: ShapePath.MiterJoin

                        PathPolyline {
                            path: ThemeShapes.banner(10, 12, banner.width - 20, banner.height - 18, frame.footRoom - 3, 1)
                        }
                    }
                }

                // The crossbar, and the finials on its ends.
                Rectangle {
                    y: 1
                    width: parent.width
                    height: 6
                    radius: 3
                    border.width: 0.5
                    border.color: "#0b0a0a"
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#7a5a3a" }
                        GradientStop { position: 1; color: "#3a2616" }
                    }
                }

                Repeater {
                    model: 2

                    Rectangle {
                        required property int index
                        x: index === 0 ? 0 : banner.width - width
                        y: 0
                        width: 8
                        height: 8
                        radius: 4
                        color: Services.DesktopTheme.accent2Of(frame.themeId)
                        border.width: 0.5
                        border.color: "#0b0a0a"
                    }
                }
            }

            Repeater {
                model: frame.hasTitle ? 2 : 0

                Glyph {
                    required property int index
                    x: index === 0 ? titleText.x - width - 9 : titleText.x + titleText.width + 9
                    y: titleText.y + (titleText.height - height) / 2
                    text: "swords"
                    font.pixelSize: 16
                    color: Colors.withAlpha(Services.DesktopTheme.accent2Of(frame.themeId), 0.8)
                }
            }
        }
    }

    Component {
        id: codexFrame

        // Grimoire: a leaf of black vellum in a fine rule of bone, briar
        // grown in over its four corners (in from the edge: the widget's
        // surface ends at its frame), and a rule of witchfire run out from
        // the title to a thorn.
        Item {
            id: codex

            readonly property color bone: Services.DesktopTheme.accent2Of(frame.themeId)

            Rectangle {
                anchors.fill: parent
                border.width: 1
                border.color: Colors.withAlpha(codex.bone, 0.24)
                gradient: Gradient {
                    GradientStop { position: 0; color: Colors.withAlpha("#181215", 0.9) }
                    GradientStop { position: 1; color: Colors.withAlpha("#0c090b", 0.92) }
                }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                color: "transparent"
                border.width: 1
                border.color: Colors.withAlpha(codex.bone, 0.12)
            }

            Repeater {
                // [top or foot, left or right]
                model: [[0, 0], [0, 1], [1, 0], [1, 1]]

                Thorns {
                    required property var modelData
                    readonly property bool foot: modelData[0] === 1
                    x: modelData[1] === 0 ? 6 : frame.width - 6 - width
                    y: foot ? frame.height - 4 : 4
                    width: Math.min(46, frame.width / 4)
                    dir: foot ? -1 : 1
                    pitch: 12
                    size: 4.4
                    seed: modelData[0] * 5 + modelData[1] * 3 + frame.title.length
                    color: Colors.withAlpha(codex.bone, 0.55)
                }
            }

            Item {
                visible: frame.hasTitle
                x: titleText.x + titleText.implicitWidth + 12
                y: Math.round(titleText.y + titleText.height / 2)
                width: Math.max(0, frame.width - frame.st.pad - x + 4)
                height: 1

                Rectangle {
                    width: parent.width - 5
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Colors.withAlpha(frame.accent, 0.6) }
                        GradientStop { position: 1; color: Colors.withAlpha(frame.accent, 0.15) }
                    }
                }

                // The thorn it ends in.
                Thorns {
                    x: parent.width - 12
                    y: 0.5
                    width: 12
                    dir: -1
                    pitch: 30
                    size: 4.4
                    seed: 2
                    color: Colors.withAlpha(frame.accent, 0.55)
                }
            }
        }
    }

    Component {
        id: sumiFrame

        // Sekiro: black lacquer under a fine gold line, the title brushed
        // over a swash of crimson ink as the game strikes its words, and
        // the posture gauge's chevrons at the head's two ends.
        Item {
            Rectangle {
                anchors.fill: parent
                border.width: 1
                border.color: Colors.withAlpha("#c9a55c", 0.2)
                gradient: Gradient {
                    GradientStop { position: 0; color: Colors.withAlpha("#1a1415", 0.9) }
                    GradientStop { position: 1; color: Colors.withAlpha("#0c0a0b", 0.9) }
                }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                color: "transparent"
                border.width: 1
                border.color: Colors.withAlpha("#c9a55c", 0.3)
            }

            BrushStroke {
                visible: frame.hasTitle
                x: frame.st.pad - 12
                y: titleText.y + (titleText.height - height) / 2 + 1
                width: Math.min(frame.width - frame.st.pad + 4, titleText.implicitWidth + 70)
                height: titleText.implicitHeight + 12
                ink: Colors.withAlpha(frame.accent, 0.6)
                seed: frame.title.length * 0.37 + 1
                dry: 0.75
                weight: 0.82
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Colors.withAlpha("#efe7d6", 0.55)
                    strokeWidth: 1
                    startX: 13
                    startY: 9
                    PathLine { x: 9; y: 13 }
                    PathLine { x: 13; y: 17 }
                    PathMove { x: frame.width - 13; y: 9 }
                    PathLine { x: frame.width - 9; y: 13 }
                    PathLine { x: frame.width - 13; y: 17 }
                }
            }
        }
    }

    Text {
        id: titleText
        x: frame.centredTitle ? Math.round((frame.width - implicitWidth) / 2) : frame.room + frame.st.pad + (frame.st.frame === "neon" ? 4 : frame.st.frame === "instrument" ? 15 : 0)
        y: frame.room + frame.headRoom + frame.st.pad
        visible: frame.hasTitle
        rotation: frame.st.frame === "scrap" ? -1.5 : 0
        text: (frame.st.frame === "chamfer" ? "▸ " : "") + WidgetStyle.label(frame.title, frame.st)
        font.family: frame.st.frame === "scrap" ? Waste.type : frame.st.ui ?? frame.st.cjk ?? (frame.st.frame === "chamfer" ? frame.st.mono : frame.st.font)
        font.pixelSize: ({ neon: 15, washi: 12, lancet: 17, clipping: 13, scrap: 13, gilt: 11, brass: 16, instrument: 11, patta: 16, banner: 17, sumi: 16, codex: 16 })[frame.st.frame] ?? 11
        font.weight: frame.st.frame === "chamfer" || frame.st.frame === "clipping" || frame.st.frame === "instrument" || frame.st.frame === "sumi" ? Font.Bold : frame.st.frame === "neon" || frame.st.frame === "scrap" || frame.st.frame === "brass" || frame.st.frame === "patta" || frame.st.frame === "banner" || frame.st.frame === "codex" ? Font.Normal : frame.st.frame === "gilt" ? Font.DemiBold : Font.Medium
        font.letterSpacing: frame.st.labelSpacing
        font.capitalization: WidgetStyle.caps(frame.st)
        color: frame.st.frame === "scrap" ? Waste.tapeInk : frame.st.frame === "sumi" ? "#f3ecdf" : WidgetStyle.labelColor(frame.themeId)
    }

    Column {
        id: body
        x: frame.room + frame.st.pad
        y: frame.room + frame.tabRoom + frame.headRoom + frame.st.pad + (frame.hasTitle ? titleText.implicitHeight + frame.spacing : 0)
        spacing: frame.spacing
    }

    // Broadsheet: the paper over the print, the ink soaked into it, the
    // light across it and the tape.
    Loader {
        anchors.fill: parent
        anchors.margins: frame.room
        active: frame.sheet !== null && frame.inkOver
        sourceComponent: NewsprintInk {
            sheet: frame.sheet as Newsprint
        }
    }
}
