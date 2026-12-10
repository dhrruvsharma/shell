pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.colors
import qs.components
import qs.modules.lock.themes.grimoire
import qs.modules.lock.themes.observatory

// Grimoire: a reading. The desktop sinks into the dark with ash on the air
// (shaders/desktop_grimoire.frag), and five cards of the old trumps are
// dealt face down across it and turned over one by one: the High
// Priestess, who keeps what is hidden (lock), the Moon (sleep), the
// Hermit, who goes off with his lamp (log out), the Wheel (restart) and
// Death (shut down), each drawn in bone and ink with its witchfire lit.
// Pointed at, a card lifts and its fire burns up. Chosen, the card is
// drawn up to the middle and burns away like a page held to a candle (the
// Wheel turning as it goes) while the dark closes in.
PowerScene {
    id: scene

    introMs: 1100
    outroMs: 420
    riteMs: 2600
    quickMs: 320
    ambient: true

    readonly property var cards: [
        { numeral: "II", name: "The High Priestess", gloss: "keep your secrets · lock" },
        { numeral: "XVIII", name: "The Moon", gloss: "dream a while · sleep" },
        { numeral: "IX", name: "The Hermit", gloss: "go off with your lamp · log out" },
        { numeral: "X", name: "The Wheel", gloss: "turn again · restart" },
        { numeral: "XIII", name: "Death", gloss: "the end of things · shut down" }
    ]
    readonly property var endings: ({
        logout: ["The Hermit goes", "taking his lamp with him · logging out"],
        reboot: ["The wheel turns", "what ends begins again · restarting"],
        poweroff: ["Death", "the candle is put out · shutting down"]
    })

    readonly property var hour: Hex.hourAt(menu.now)
    readonly property var moon: Hex.moonAt(menu.now)

    readonly property real cardW: 178 * sc
    readonly property real cardH: 300 * sc
    readonly property real pitch: 222 * sc
    readonly property real cardY: height * 0.5 - cardH / 2 - 10 * sc

    function cardX(i) {
        return width / 2 + (i - 2) * pitch;
    }

    readonly property real dusk: ease(intro, 0, 0.7)
    readonly property real dark: chosen >= 0 && !quickChosen ? ease(rite, 0.55, 0.97) : 0

    // ── The dark ─────────────────────────────────────────────────────────

    PowerGrade {
        menu: scene.menu
        amount: scene.dusk
        saturation: 0.3
        brightness: 0.36
        contrast: 1.08
        duo: 0.5
        shadowColor: "#0a0708"
        lightColor: Qt.tint("#8a7f74", Colors.withAlpha(Hex.witchfire, 0.2))
        vignette: 0.8
    }

    ShaderEffect {
        anchors.fill: parent
        opacity: scene.dusk * (1 - scene.dark)

        property real itemWidth: width
        property real itemHeight: height
        property real boot: 1
        property real lineScale: 1
        property real drift: scene.menu.time * 14 * scene.sc
        property real chrome: 1
        property real unit: scene.sc
        property color ashColor: "#b3aca4"
        property color fireColor: Hex.witchfire
        property color smokeColor: "#2a2427"

        fragmentShader: Qt.resolvedUrl("../../shaders/desktop_grimoire.frag.qsb")
    }

    // ── The question ─────────────────────────────────────────────────────

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: scene.cardY - 150 * scene.sc
        spacing: 4 * scene.sc
        opacity: scene.seg(scene.intro, 0.35, 0.9) * (1 - scene.aside)

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "The cards are laid"
            font.family: Hex.display
            font.pixelSize: 50 * scene.sc
            color: Hex.boneLight
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: ("The hour of " + Hex.planets[scene.hour.ruler].the + "  ·  " + scene.moon.name + "  ·  " + scene.menu.userName + ", up " + scene.uptimeText(scene.menu.uptime)).toUpperCase()
            font.family: Hex.book
            font.pixelSize: 12 * scene.sc
            font.letterSpacing: 2.2 * scene.sc
            color: Colors.withAlpha(Hex.boneLight, 0.6)
        }
    }

    // ── The cards ────────────────────────────────────────────────────────

    Repeater {
        model: scene.actions.length

        Item {
            id: card

            required property int index
            readonly property bool lit: scene.current === index
            readonly property bool picked: scene.chosen === index
            // Dealt from the middle, then turned over, one after another.
            readonly property real dealt: scene.seg(scene.intro, 0.05 + index * 0.07, 0.42 + index * 0.07)
            readonly property real turned: scene.ease(scene.intro, 0.42 + index * 0.08, 0.66 + index * 0.08)
            // Chosen: drawn up to the middle, then burnt.
            readonly property real drawn: picked && !scene.quickChosen ? scene.ease(scene.rite, 0, 0.32) : 0
            readonly property real burn: picked && !scene.quickChosen ? scene.lin(scene.rite, 0.3, 1.1) : 0
            readonly property real flare: picked && scene.quickChosen ? Math.sin(Math.PI * scene.rite) : 0

            property real lift: lit || picked ? 1 : 0
            Behavior on lift {
                NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
            }

            readonly property real homeX: scene.cardX(index) - scene.cardW / 2
            readonly property real homeY: scene.cardY - 16 * scene.sc * lift

            x: (scene.width / 2 - scene.cardW / 2) + (homeX - (scene.width / 2 - scene.cardW / 2)) * dealt + (scene.width / 2 - scene.cardW / 2 - homeX) * drawn
            y: homeY + (1 - dealt) * 140 * scene.sc + (scene.height * 0.44 - scene.cardH / 2 - homeY) * drawn + (picked ? 0 : scene.aside * 50 * scene.sc)
            z: picked ? 10 : lit ? 5 : 0
            width: scene.cardW
            height: scene.cardH
            scale: 1 + 0.32 * drawn + 0.04 * flare
            rotation: (1 - dealt) * (index - 2) * -7
            opacity: Math.min(1, dealt * 1.5) * (picked ? 1 : 1 - scene.aside)

            // Its light on the cloth.
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 1.5
                height: parent.height * 1.25
                radius: width / 2
                visible: card.turned > 0.5
                opacity: (0.12 + 0.3 * card.lift + 0.3 * card.flare) * (1 - card.burn)
                color: Hex.witchfire
                layer.enabled: true
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blur: 1
                    blurMax: 64
                }
            }

            Item {
                id: leaf
                anchors.fill: parent

                // Burning, it's drawn through the burn shader.
                layer.enabled: card.burn > 0
                layer.smooth: true
                layer.effect: ShaderEffect {
                    property real itemWidth: leaf.width
                    property real itemHeight: leaf.height
                    property real progress: card.burn
                    property color fireColor: Hex.witchfire
                    property color hotColor: Hex.flameHi

                    fragmentShader: Qt.resolvedUrl("../../shaders/lock_burn.frag.qsb")
                }

                transform: Rotation {
                    origin.x: leaf.width / 2
                    origin.y: leaf.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: 180 * (1 - card.turned)
                }

                // The back: black, a rule of bone with briar at its corners,
                // the star of the planets and an eye.
                Item {
                    anchors.fill: parent
                    visible: card.turned < 0.5

                    Rectangle {
                        anchors.fill: parent
                        radius: 6 * scene.sc
                        color: "#0d0a0c"
                        border.width: Math.max(1, 1.5 * scene.sc)
                        border.color: Colors.withAlpha(Hex.boneLight, 0.6)
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 7 * scene.sc
                        color: "transparent"
                        border.width: Math.max(1, scene.sc)
                        border.color: Colors.withAlpha(Hex.boneLight, 0.25)
                    }

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: Colors.withAlpha(Hex.boneLight, 0.55)
                            strokeWidth: Math.max(1, 1.2 * scene.sc)
                            joinStyle: ShapePath.MiterJoin

                            PathPolyline {
                                path: {
                                    const pts = [];
                                    const r = scene.cardW * 0.34;
                                    for (let k = 0; k <= 7; k++) {
                                        const a = (-90 + ((k * 3) % 7) * 360 / 7) * Math.PI / 180;
                                        pts.push(Qt.point(scene.cardW / 2 + r * Math.cos(a), scene.cardH / 2 + r * Math.sin(a)));
                                    }
                                    return pts;
                                }
                            }
                        }

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: Colors.withAlpha(Hex.boneLight, 0.4)
                            strokeWidth: Math.max(1, scene.sc)
                            PathAngleArc { centerX: scene.cardW / 2; centerY: scene.cardH / 2; radiusX: scene.cardW * 0.4; radiusY: scene.cardW * 0.4; startAngle: 0; sweepAngle: 360 }
                        }
                    }

                    WitchEye {
                        anchors.centerIn: parent
                        width: 30 * scene.sc
                        height: 16 * scene.sc
                        lineWidth: Math.max(1, 1.3 * scene.sc)
                        stroke: Hex.boneLight
                        pupil: Hex.witchfire
                    }

                    Repeater {
                        model: 4

                        Thorns {
                            required property int index
                            readonly property bool foot: index > 1
                            x: index % 2 === 0 ? 8 * scene.sc : scene.cardW - 8 * scene.sc - width
                            y: foot ? scene.cardH - 7 * scene.sc : 7 * scene.sc
                            width: 40 * scene.sc
                            dir: foot ? -1 : 1
                            pitch: 12 * scene.sc
                            size: 4.2 * scene.sc
                            seed: index * 5 + 1
                            color: Colors.withAlpha(Hex.boneLight, 0.5)
                        }
                    }
                }

                // The face: black vellum in a rule of bone, the trump's
                // number at its head, its picture, its name at its foot.
                Item {
                    anchors.fill: parent
                    visible: card.turned >= 0.5

                    Rectangle {
                        anchors.fill: parent
                        radius: 6 * scene.sc
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#1b1517" }
                            GradientStop { position: 1; color: "#0f0b0d" }
                        }
                        border.width: Math.max(1, 1.5 * scene.sc)
                        border.color: card.lift > 0 || card.picked ? Qt.tint(Colors.withAlpha(Hex.boneLight, 0.8), Colors.withAlpha(Hex.witchfire, card.lift)) : Colors.withAlpha(Hex.boneLight, 0.7)
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 7 * scene.sc
                        color: "transparent"
                        border.width: Math.max(1, scene.sc)
                        border.color: Colors.withAlpha(Hex.boneLight, 0.22)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 16 * scene.sc
                        text: scene.cards[card.index].numeral
                        font.family: Hex.caps
                        font.pixelSize: 17 * scene.sc
                        font.letterSpacing: 2 * scene.sc
                        color: Colors.withAlpha(Hex.boneLight, 0.8)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 16 * scene.sc
                        width: parent.width - 20 * scene.sc
                        horizontalAlignment: Text.AlignHCenter
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 12
                        text: scene.cards[card.index].name
                        font.family: Hex.display
                        font.pixelSize: 25 * scene.sc
                        color: card.lift > 0.5 || card.picked ? Hex.flameHi : Hex.boneLight
                    }

                    // The picture.
                    Item {
                        id: art
                        x: 18 * scene.sc
                        y: 48 * scene.sc
                        width: parent.width - 36 * scene.sc
                        height: parent.height - 108 * scene.sc

                        readonly property real kindle: 0.55 + 0.45 * Math.max(card.lift, card.flare) + (card.picked ? 0.3 : 0)

                        // The High Priestess: an eye under a crescent, the
                        // veil drawn either side.
                        Item {
                            anchors.fill: parent
                            visible: card.index === 0

                            Shape {
                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer

                                ShapePath {
                                    fillColor: Colors.withAlpha(Hex.boneLight, 0.85)
                                    strokeColor: "transparent"
                                    // A crescent: the outer arc, the inner one back.
                                    startX: art.width / 2 - 22 * scene.sc
                                    startY: art.height * 0.2
                                    PathArc { x: art.width / 2 + 22 * scene.sc; y: art.height * 0.2; radiusX: 23 * scene.sc; radiusY: 23 * scene.sc; direction: PathArc.Counterclockwise }
                                    PathArc { x: art.width / 2 - 22 * scene.sc; y: art.height * 0.2; radiusX: 28 * scene.sc; radiusY: 28 * scene.sc; direction: PathArc.Clockwise }
                                }

                                // The veil, falling in folds either side.
                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: Colors.withAlpha(Hex.boneLight, 0.45)
                                    strokeWidth: Math.max(1, scene.sc)
                                    startX: 6 * scene.sc
                                    startY: 0
                                    PathQuad { x: 10 * scene.sc; y: art.height; controlX: 30 * scene.sc; controlY: art.height * 0.5 }
                                    PathMove { x: 18 * scene.sc; y: 0 }
                                    PathQuad { x: 24 * scene.sc; y: art.height; controlX: 44 * scene.sc; controlY: art.height * 0.55 }
                                    PathMove { x: art.width - 6 * scene.sc; y: 0 }
                                    PathQuad { x: art.width - 10 * scene.sc; y: art.height; controlX: art.width - 30 * scene.sc; controlY: art.height * 0.5 }
                                    PathMove { x: art.width - 18 * scene.sc; y: 0 }
                                    PathQuad { x: art.width - 24 * scene.sc; y: art.height; controlX: art.width - 44 * scene.sc; controlY: art.height * 0.55 }
                                }
                            }

                            WitchEye {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height * 0.5
                                width: 62 * scene.sc
                                height: 32 * scene.sc
                                lineWidth: Math.max(1, 1.8 * scene.sc)
                                stroke: Hex.boneLight
                                pupil: Qt.tint(Hex.witchfire, Colors.withAlpha(Hex.flameHi, art.kindle - 0.55))
                            }
                        }

                        // The Moon, as it is tonight.
                        Orb {
                            anchors.centerIn: parent
                            visible: card.index === 1
                            width: Math.min(parent.width, parent.height) * 1.1
                            height: width
                            illum: Math.max(0.12, scene.moon.illum)
                            waxing: scene.moon.waxing
                            lightColor: "#e6dcc6"
                            darkColor: "#1a1417"
                            glow: art.kindle
                        }

                        // The Hermit's lamp: a black candle burning.
                        Candle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            visible: card.index === 2
                            width: 64 * scene.sc
                            height: parent.height * 0.95
                            bodyWidth: 22 * scene.sc
                            burn: 0.7
                            alive: scene.menu.interactive || card.picked
                            seed: 3
                        }

                        // The Wheel: the star of the planets in its ring,
                        // turning as the ceremony runs.
                        Shape {
                            id: wheel
                            anchors.centerIn: parent
                            visible: card.index === 3
                            width: Math.min(parent.width, parent.height)
                            height: width
                            rotation: card.picked ? scene.rite * 300 : 0
                            preferredRendererType: Shape.CurveRenderer

                            readonly property real c: width / 2

                            ShapePath {
                                strokeColor: "transparent"
                                fillColor: Colors.withAlpha(Hex.boneLight, 0.55)
                                PathSvg { path: ThemeShapes.thornRing(wheel.c, wheel.c, wheel.c * 0.78, 16, 5 * scene.sc, 13, 1, 0) }
                            }

                            ShapePath {
                                fillColor: "transparent"
                                strokeColor: Hex.boneLight
                                strokeWidth: Math.max(1, 1.6 * scene.sc)
                                PathAngleArc { centerX: wheel.c; centerY: wheel.c; radiusX: wheel.c * 0.78; radiusY: wheel.c * 0.78; startAngle: 0; sweepAngle: 360 }
                            }

                            ShapePath {
                                fillColor: "transparent"
                                strokeColor: Qt.tint(Colors.withAlpha(Hex.boneLight, 0.7), Colors.withAlpha(Hex.witchfire, art.kindle - 0.4))
                                strokeWidth: Math.max(1, 1.4 * scene.sc)
                                joinStyle: ShapePath.MiterJoin

                                PathPolyline {
                                    path: {
                                        const pts = [];
                                        const r = wheel.c * 0.68;
                                        const cc = wheel.c;
                                        for (let k = 0; k <= 7; k++) {
                                            const a = (-90 + ((k * 3) % 7) * 360 / 7) * Math.PI / 180;
                                            pts.push(Qt.point(cc + r * Math.cos(a), cc + r * Math.sin(a)));
                                        }
                                        return pts;
                                    }
                                }
                            }
                        }

                        // Death: the skull, its eyes lit.
                        Skull {
                            anchors.centerIn: parent
                            visible: card.index === 4
                            width: Math.min(parent.width * 0.78, parent.height * 0.65)
                            height: width * 1.2
                            glow: art.kindle
                            hatch: Math.max(2.2, 3 * scene.sc)
                        }
                    }
                }
            }

            PowerHit {
                anchors.fill: parent
                menu: scene.menu
                index: card.index
            }
        }
    }

    // What each would do, under it.
    Repeater {
        model: scene.actions.length

        Text {
            id: gloss

            required property int index
            readonly property bool lit: scene.current === index

            x: scene.cardX(index) - width / 2
            y: scene.cardY + scene.cardH + 26 * scene.sc
            opacity: scene.seg(scene.intro, 0.6 + index * 0.06, 1) * (1 - scene.aside) * (lit ? 1 : 0.62)
            text: scene.cards[index].gloss
            font.family: Hex.book
            font.italic: true
            font.pixelSize: 15 * scene.sc
            color: lit ? Hex.witchfire : Hex.boneLight

            Behavior on opacity {
                NumberAnimation { duration: 220 }
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: scene.height - 82 * scene.sc
        opacity: scene.seg(scene.intro, 0.7, 1) * 0.6 * (1 - scene.aside)
        text: "Esc · leave the cards be"
        font.family: Hex.book
        font.italic: true
        font.pixelSize: 15 * scene.sc
        color: Hex.boneLight
    }

    // ── The dark closing in, and the last words ──────────────────────────

    Rectangle {
        anchors.fill: parent
        color: "#050304"
        opacity: scene.dark * 0.97
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: scene.height * 0.44
        visible: scene.chosen >= 0 && !scene.quickChosen
        opacity: scene.seg(scene.rite, 0.8, 0.98)
        spacing: 10 * scene.sc

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: (scene.endings[scene.chosenId] ?? ["", ""])[0]
            font.family: Hex.display
            font.pixelSize: 68 * scene.sc
            color: Hex.boneLight
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: (scene.endings[scene.chosenId] ?? ["", ""])[1]
            font.family: Hex.book
            font.italic: true
            font.pixelSize: 19 * scene.sc
            font.letterSpacing: 1 * scene.sc
            color: Colors.withAlpha(Hex.boneLight, 0.7)
        }
    }
}
