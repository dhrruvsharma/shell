pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import qs.components
import qs.modules.desktoptheme
import qs.modules.lock
import qs.services as Services

// "Summoning" theme: a circle chalked on the floor at the witching hour.
//
// Lock-in: the desktop burns away like a page held to a candle, the
// witchfire running in from its edges, and leaves the wallpaper sunk in
// the dark with ash drifting through it. A summoning circle lies there,
// its ring written with the names of the seven planets, the star of the
// planets inside it and a skull at its middle. The passcode works it:
// each keystroke lights a candle at one of the star's points, starting
// from the planet the day belongs to and following its lines; then the
// lines themselves burn, one a key; then the names of the ring wake, and
// the skull's eyes kindle the while. A wrong one blows the flames low and
// bloodies the chalk, and closes one of the eyes that watch over you (the
// faillock lives); at a lockout every eye is shut and the circle broken.
// Coming home seals the pact: the whole circle blazes, the souls you've
// bound (XP) are counted and you may rise in the art; then the page
// un-burns over the desktop.
//
// Theme contract (see ThemeHost): ctx, shot, shown, still, minScale.
Item {
    id: rite

    required property LockContext ctx
    property url shot
    property bool shown: true
    property bool still: false
    property real minScale: 0.7

    readonly property real sc: Math.max(minScale, Math.min(2, Math.min(width / 1920, height / 1080)))
    readonly property real edge: 64 * sc

    // Choreography.
    property real opening: 0
    property real uiIn: 0
    property real gust: 0
    property real shakeX: 0
    property real flare: 0
    property real rewardIn: 0
    property real promote: 0

    readonly property bool granted: ctx.phase === "granted" || ctx.phase === "exiting"
    readonly property var reward: ctx.reward
    readonly property bool broken: ctx.lockedOut && ctx.cells === 0
    readonly property var hm: Qt.formatDateTime(ctx.now, "h:mm AP").split(" ")

    // What the passcode has worked so far.
    readonly property real litTarget: granted ? 7 : still ? 3 : Math.min(ctx.cells, 7)
    readonly property real linesTarget: granted ? 7 : still ? 0 : Math.max(0, Math.min(ctx.cells - 7, 7))
    readonly property real namesTarget: granted ? 7 : still ? 0 : Math.max(0, Math.min(ctx.cells - 14, 7))
    property real lit: litTarget
    property real lines: linesTarget
    property real names: namesTarget
    Behavior on lit {
        NumberAnimation { duration: rite.granted ? 500 : 240; easing.type: Easing.OutCubic }
    }
    Behavior on lines {
        NumberAnimation { duration: rite.granted ? 650 : 300; easing.type: Easing.OutCubic }
    }
    Behavior on names {
        NumberAnimation { duration: rite.granted ? 650 : 260; easing.type: Easing.OutCubic }
    }

    // The hour, the moon and the day move on once a minute.
    property date minute: new Date()
    readonly property var hour: Hex.hourAt(minute)
    readonly property var moon: Hex.moonAt(minute)

    Connections {
        target: rite.ctx

        function onNowChanged() {
            const n = rite.ctx.now;
            if (n.getMinutes() !== rite.minute.getMinutes() || n.getHours() !== rite.minute.getHours())
                rite.minute = n;
        }
    }

    // Souls (XP) on the card: follow the stored XP, but run up from the old
    // value during the reward.
    property real shownXp: Services.LockStats.xp
    readonly property int shownLevel: Services.LockStats.levelFor(shownXp)
    readonly property int levelFloor: Services.LockStats.xpForLevel(shownLevel)
    readonly property int levelCeil: Services.LockStats.xpForLevel(shownLevel + 1)
    property bool rewarding: false
    property int _seenLevel: 0

    component Words: Text {
        font.family: Hex.book
        color: Hex.alpha(Hex.boneLight, 0.82)
    }

    Component.onCompleted: {
        _seenLevel = shownLevel;
        if (still) {
            opening = 1;
            uiIn = 1;
        } else if (shown) {
            startIntro();
        } else {
            introFallback.start();
        }
    }

    onShownLevelChanged: {
        if (rewarding && _seenLevel > 0 && shownLevel > _seenLevel)
            promoteFx.restart();
        _seenLevel = shownLevel;
    }

    onShownChanged: if (shown && !still) startIntro()

    property bool _introStarted: false

    function startIntro() {
        if (_introStarted)
            return;
        _introStarted = true;
        introFallback.stop();
        intro.start();
    }

    Timer {
        id: introFallback
        interval: 500
        onTriggered: rite.startIntro()
    }

    Connections {
        target: rite.ctx

        function onPhaseChanged() {
            if (rite.ctx.phase === "exiting") {
                intro.stop();
                outro.start();
            }
        }

        function onDenied(costLife) {
            deniedFx.restart();
        }

        function onGranted() {
            if (rite.reward) {
                rite.rewarding = true;
                rite.shownXp = rite.reward.xpBefore;
                soulsFill.restart();
            }
            grantFx.restart();
        }
    }

    // ── The dark ─────────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        color: "#060506"
    }

    Image {
        id: wallpaper
        anchors.fill: parent
        source: "file://" + Quickshell.env("HOME") + "/.cache/current_wallpaper"
        sourceSize: Qt.size(Math.max(1, width), Math.max(1, height))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        visible: false
    }

    // The wallpaper, sunk in the dark and warmed by the fire.
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        visible: wallpaper.status === Image.Ready
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: Math.max(8, Math.round(24 * rite.sc))
        blur: 0.35
        saturation: -0.55
        brightness: -0.5 - (rite.broken ? 0.12 : 0)
        colorization: 0.22
        colorizationColor: Hex.flameDeep
    }

    // Ash on the air, embers rising, the dark in the corners.
    ShaderEffect {
        anchors.fill: parent

        property real itemWidth: width
        property real itemHeight: height
        property real boot: 1
        property real lineScale: 1
        property real drift: rite.ctx.ambientTime * 16 * rite.sc
        property real chrome: 1
        property real unit: rite.sc
        property color ashColor: "#b3aca4"
        property color fireColor: Hex.witchfire
        property color smokeColor: "#2a2427"

        fragmentShader: Qt.resolvedUrl("../../../../shaders/desktop_grimoire.frag.qsb")
    }

    // Shade behind the words.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.48; color: "transparent" }
            GradientStop { position: 0.66; color: Hex.alpha("#000000", 0.45) }
            GradientStop { position: 1; color: Hex.alpha("#000000", 0.6) }
        }
    }

    LockInput {
        ctx: rite.ctx
        active: !rite.still
        onEscapePressed: rite.ctx.clearInput()
    }

    // ── The circle ───────────────────────────────────────────────────
    SummoningCircle {
        readonly property real size: 640 * rite.sc
        x: rite.width * 0.31 - size / 2 + rite.shakeX
        y: rite.height * 0.5 - size / 2
        width: size
        height: size
        sc: rite.sc
        first: rite.hour.dayRuler
        lit: rite.lit
        lines: rite.lines
        names: rite.names
        flare: rite.flare
        gust: rite.gust
        broken: rite.broken
        turn: rite.still ? 0 : rite.ctx.ambientTime * 1.6 + rite.flare * 40
        opacity: 0.35 + 0.65 * rite.uiIn
        scale: 0.94 + 0.06 * rite.uiIn
    }

    // ── The words ────────────────────────────────────────────────────
    Column {
        id: card
        x: rite.width * 0.58
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4 * rite.sc
        opacity: rite.uiIn
        transform: Translate { x: (1 - rite.uiIn) * 24 * rite.sc }

        Row {
            spacing: 12 * rite.sc

            Text {
                id: time
                text: rite.hm[0]
                font.family: Hex.display
                font.pixelSize: 132 * rite.sc
                color: Hex.boneLight
            }

            Text {
                anchors.baseline: time.baseline
                text: (rite.hm[1] ?? "").toLowerCase().split("").join(".") + "."
                font.family: Hex.caps
                font.pixelSize: 30 * rite.sc
                color: Hex.witchfire
            }
        }

        Words {
            text: "The hour of " + Hex.planets[rite.hour.ruler].the + ", " + Hex.hourName(rite.hour).replace(" hour", "")
            font.pixelSize: 26 * rite.sc
            font.italic: true
            color: Hex.witchfire
        }

        Words {
            text: Hex.date(rite.minute) + "  ·  " + Hex.witching(rite.minute).replace("The witching hour strikes in", "the witching hour in").replace("It is the witching hour", "the witching hour")
            font.pixelSize: 19 * rite.sc
            color: Hex.alpha(Hex.boneLight, 0.72)
        }

        // A rule of thorns with an eye open at its middle.
        Item {
            width: 470 * rite.sc
            height: 40 * rite.sc

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: Math.max(1, rite.sc)
                color: Hex.alpha(Hex.boneLight, 0.45)
            }

            Repeater {
                model: [[0, -1], [0, 1], [1, -1], [1, 1]]

                Thorns {
                    required property var modelData
                    x: modelData[0] === 0 ? 4 * rite.sc : parent.width / 2 + 22 * rite.sc
                    y: parent.height / 2
                    width: parent.width / 2 - 26 * rite.sc
                    dir: modelData[1]
                    pitch: 26 * rite.sc
                    size: 4.4 * rite.sc
                    seed: modelData[0] * 3 + (modelData[1] > 0 ? 7 : 1)
                    color: Hex.alpha(Hex.boneLight, 0.5)
                }
            }

            WitchEye {
                anchors.centerIn: parent
                width: 30 * rite.sc
                height: 16 * rite.sc
                lineWidth: Math.max(1, 1.4 * rite.sc)
                open: rite.broken ? 0.08 : 1
                stroke: Hex.boneLight
                pupil: rite.ctx.denying || rite.broken ? Hex.danger : Hex.witchfire
            }
        }

        // What the circle is doing.
        Text {
            readonly property var c: rite.ctx
            text: rite.granted ? "The pact is sealed"
                : c.phase === "verifying" ? "The spirits weigh your words…"
                : c.denying ? "The circle rejects you"
                : rite.broken ? "The circle is broken"
                : c.cells > 21 ? "The circle is complete"
                : c.cells > 14 ? (c.cells === 15 ? "A name awakes" : (c.cells - 14) + " names awake")
                : c.cells > 7 ? (c.cells === 8 ? "A line of the star burns" : (c.cells - 7) + " lines of the star burn")
                : c.cells > 0 ? (c.cells === 1 ? "A candle is lit" : c.cells + " candles are lit")
                : "Speak the words"
            font.family: Hex.display
            font.pixelSize: 54 * rite.sc
            color: c.denying || rite.broken ? Hex.danger : rite.granted ? Hex.flameHi : Hex.boneLight
        }

        Words {
            readonly property var c: rite.ctx
            text: rite.granted
                ? (rite.reward ? "+" + Math.round(rite.reward.total * Math.min(1, rite.rewardIn * 1.3)) + " souls bound, " + c.userName + (rite.promote > 0 ? "  ·  now a " + Hex.rank(rite.shownLevel) : "") : "welcome back, " + c.userName)
                : c.message.length > 0 ? c.message
                : rite.broken ? "it mends in " + (c.lockoutClock || "a while")
                : c.capsLock ? "caps lock is on"
                : c.lastLife ? "one more and the circle breaks for " + Math.round(c.unlockTime / 60) + " minutes"
                : c.denying ? "the flames gutter out; begin again"
                : c.cells > 0 ? (c.combo >= 6 ? "a steady hand traces the star" : "keep going, then press Enter")
                : "type your password; each letter lights a candle"
            font.pixelSize: 24 * rite.sc
            font.italic: true
            opacity: rite.granted ? rite.rewardIn : 1
            color: !rite.granted && (c.message.length > 0 || rite.broken || c.capsLock || c.lastLife) ? Hex.danger : Hex.alpha(Hex.boneLight, 0.82)
        }

        Words {
            visible: rite.granted && rite.reward !== null
            width: Math.min(implicitWidth, rite.width * 0.36)
            elide: Text.ElideRight
            opacity: rite.rewardIn
            text: rite.reward
                ? rite.reward.lines.map(l => l.label.toLowerCase() + " +" + l.xp).join("  ·  ")
                  + (rite.reward.multiplier > 1 ? "  ·  streak ×" + rite.reward.multiplier.toFixed(2) : "")
                : ""
            font.pixelSize: 18 * rite.sc
            color: Hex.alpha(Hex.boneLight, 0.62)
        }

        // The eyes that watch over you: the faillock lives.
        Row {
            topPadding: 14 * rite.sc
            spacing: 16 * rite.sc
            visible: !rite.granted && rite.ctx.maxLives > 0

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10 * rite.sc

                Repeater {
                    model: rite.ctx.maxLives

                    WitchEye {
                        required property int index
                        readonly property bool watching: !rite.ctx.lockedOut && index < rite.ctx.lives
                        width: 34 * rite.sc
                        height: 18 * rite.sc
                        lineWidth: Math.max(1, 1.5 * rite.sc)
                        open: watching ? 1 : 0.08
                        stroke: watching ? Hex.boneLight : Hex.alpha(Hex.boneLight, 0.4)
                        pupil: watching ? Hex.witchfire : "transparent"

                        Behavior on open {
                            NumberAnimation { duration: 420; easing.type: Easing.InOutSine }
                        }
                    }
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1 * rite.sc

                Text {
                    text: rite.ctx.lockedOut ? "Every eye is shut"
                        : rite.ctx.lives >= rite.ctx.maxLives ? "The watchers are with you"
                        : rite.ctx.maxLives - rite.ctx.lives === 1 ? "An eye has closed" : (rite.ctx.maxLives - rite.ctx.lives) + " eyes have closed"
                    font.family: Hex.caps
                    font.pixelSize: 18 * rite.sc
                    font.letterSpacing: 1.2 * rite.sc
                    color: rite.ctx.lockedOut ? Hex.danger : Hex.alpha(Hex.boneLight, 0.85)
                }

                Words {
                    text: rite.ctx.lockedOut ? "until " + (rite.ctx.lockoutClock || "the circle mends")
                        : rite.ctx.lives === 1 ? "one still open" : rite.ctx.lives + " still open"
                    font.pixelSize: 17 * rite.sc
                    font.italic: true
                    color: Hex.alpha(Hex.boneLight, 0.66)
                }
            }
        }
    }

    // ── Around the edges ─────────────────────────────────────────────
    Item {
        anchors.fill: parent
        opacity: rite.uiIn

        Column {
            x: rite.edge
            y: 40 * rite.sc
            spacing: 2 * rite.sc

            Text {
                text: "The Summoning"
                font.family: Hex.display
                font.pixelSize: 34 * rite.sc
                color: Hex.boneLight
            }

            Words {
                readonly property int s: Math.max(0, Math.floor((rite.ctx.now.getTime() - rite.ctx.lockedAt) / 1000))
                text: "a vigil of " + Math.floor(s / 3600) + ":" + String(Math.floor(s / 60) % 60).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0")
                font.pixelSize: 18 * rite.sc
                font.italic: true
                color: Hex.alpha(Hex.boneLight, 0.62)
            }
        }

        Column {
            anchors.right: parent.right
            anchors.rightMargin: rite.edge
            y: 42 * rite.sc
            spacing: 2 * rite.sc

            Words {
                anchors.right: parent.right
                readonly property real pct: Services.Battery.percentage
                readonly property bool has: pct > 0 || Services.Battery.charging
                text: !has ? "the candle burns steady" : "the candle: " + Math.round(pct) + "% left" + (Services.Battery.charging ? ", new wax pouring" : pct <= 20 ? ", guttering" : "")
                font.pixelSize: 18 * rite.sc
                font.italic: true
                color: has && pct <= 20 && !Services.Battery.charging ? Hex.danger : Hex.alpha(Hex.boneLight, 0.7)
            }

            Text {
                anchors.right: parent.right
                text: (rite.moon.name + "  ·  " + Math.floor(rite.moon.age) + (Math.floor(rite.moon.age) === 1 ? " day old" : " days old")).toUpperCase()
                font.family: Hex.caps
                font.pixelSize: 13 * rite.sc
                font.letterSpacing: 1.6 * rite.sc
                color: Hex.alpha(Hex.boneLight, 0.6)
            }

            Words {
                anchors.right: parent.right
                visible: rite.ctx.capsLock
                text: "caps lock"
                font.pixelSize: 17 * rite.sc
                font.italic: true
                color: Hex.danger
            }
        }

        // Pages added to the grimoire (achievements), top right.
        Column {
            anchors.right: parent.right
            anchors.rightMargin: rite.edge
            y: 128 * rite.sc
            spacing: 12 * rite.sc
            visible: rite.granted

            Repeater {
                model: rite.reward ? rite.reward.achievements.slice(0, 3) : []

                Item {
                    id: slip
                    required property int index
                    required property var modelData
                    readonly property real appear: LockTheme.seg(rite.rewardIn, 0.15 + index * 0.18, 0.45 + index * 0.18)
                    width: 440 * rite.sc
                    height: 70 * rite.sc
                    opacity: appear
                    transform: Translate { y: (1 - slip.appear) * -16 * rite.sc }

                    Rectangle {
                        anchors.fill: parent
                        color: Hex.vellum
                        border.width: Math.max(1, rite.sc)
                        border.color: Hex.alpha(Hex.boneLight, 0.55)

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4 * rite.sc
                            color: "transparent"
                            border.width: Math.max(1, rite.sc)
                            border.color: Hex.alpha(Hex.boneLight, 0.16)
                        }
                    }

                    Thorns {
                        x: 8 * rite.sc
                        y: 0
                        width: 60 * rite.sc
                        dir: 1
                        pitch: 14 * rite.sc
                        size: 4 * rite.sc
                        seed: slip.index + 3
                        color: Hex.alpha(Hex.boneLight, 0.55)
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 22 * rite.sc
                        spacing: 14 * rite.sc

                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            text: slip.modelData.icon
                            filled: true
                            font.pixelSize: 24 * rite.sc
                            color: Hex.witchfire
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                text: "A page is added to the grimoire: " + slip.modelData.name
                                font.family: Hex.book
                                font.pixelSize: 18 * rite.sc
                                color: Hex.boneLight
                            }

                            Words {
                                text: slip.modelData.desc
                                font.pixelSize: 14 * rite.sc
                                font.italic: true
                                color: Hex.alpha(Hex.boneLight, 0.65)
                            }
                        }
                    }
                }
            }
        }

        // The one who keeps the vigil, bottom left.
        Row {
            x: rite.edge
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 50 * rite.sc
            spacing: 24 * rite.sc

            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 96 * rite.sc
                height: width

                Rectangle {
                    id: roundelMask
                    anchors.fill: parent
                    anchors.margins: 8 * rite.sc
                    radius: width / 2
                    visible: false
                    layer.enabled: true
                }

                Image {
                    id: avatar
                    anchors.fill: roundelMask
                    source: "file://" + Quickshell.env("HOME") + "/.cache/current_avatar"
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    visible: false
                }

                MultiEffect {
                    anchors.fill: roundelMask
                    source: avatar
                    visible: avatar.status === Image.Ready
                    maskEnabled: true
                    maskSource: roundelMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                    saturation: -0.4
                    colorization: 0.14
                    colorizationColor: "#a0784a"
                }

                Shape {
                    anchors.fill: parent
                    anchors.margins: -10 * rite.sc
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: Hex.alpha(Hex.boneLight, 0.55)
                        PathSvg { path: ThemeShapes.thornRing(58 * rite.sc, 58 * rite.sc, 49 * rite.sc, 14, 6 * rite.sc, 9, 1, 6) }
                    }

                    ShapePath {
                        strokeColor: Hex.boneLight
                        strokeWidth: Math.max(1, 2.5 * rite.sc)
                        fillColor: "transparent"
                        PathAngleArc { centerX: 58 * rite.sc; centerY: 58 * rite.sc; radiusX: 48 * rite.sc; radiusY: 48 * rite.sc; startAngle: 0; sweepAngle: 360 }
                    }

                    ShapePath {
                        strokeColor: Hex.alpha(Hex.witchfire, 0.7)
                        strokeWidth: Math.max(1, rite.sc)
                        fillColor: "transparent"
                        PathAngleArc { centerX: 58 * rite.sc; centerY: 58 * rite.sc; radiusX: 41.5 * rite.sc; radiusY: 41.5 * rite.sc; startAngle: 0; sweepAngle: 360 }
                    }
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5 * rite.sc

                Row {
                    spacing: 12 * rite.sc

                    Text {
                        id: nameText
                        text: Hex.cap(rite.ctx.userName)
                        font.family: Hex.display
                        font.pixelSize: 38 * rite.sc
                        color: Hex.boneLight
                    }

                    Words {
                        anchors.baseline: nameText.baseline
                        text: "a " + Hex.rank(rite.shownLevel) + " of the " + Clocks.ordinal(rite.shownLevel) + " circle"
                        font.pixelSize: 19 * rite.sc
                        font.italic: true
                        color: rite.promote > 0 ? Hex.flameHi : Hex.witchfire
                    }
                }

                // Souls towards the next circle: a vein of witchfire, a drop
                // gathering at its head.
                Item {
                    id: vein
                    readonly property real progress: Math.max(0, Math.min(1, (rite.shownXp - rite.levelFloor) / Math.max(1, rite.levelCeil - rite.levelFloor)))
                    readonly property real head: (width - 4 * rite.sc) * progress
                    width: 320 * rite.sc
                    height: 14 * rite.sc

                    Rectangle {
                        y: 5 * rite.sc
                        width: parent.width
                        height: Math.max(1, rite.sc)
                        color: Hex.alpha(Hex.boneLight, 0.35)
                    }

                    Rectangle {
                        y: 4 * rite.sc
                        width: vein.head + 2 * rite.sc
                        height: 3.4 * rite.sc
                        radius: height / 2
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Hex.flameDeep }
                            GradientStop { position: 0.7; color: Hex.witchfire }
                            GradientStop { position: 1; color: Hex.flameHi }
                        }
                    }

                    Rectangle {
                        x: vein.head - 0.6 * rite.sc
                        y: 6 * rite.sc
                        width: 4.6 * rite.sc
                        height: 6.5 * rite.sc
                        radius: width / 2
                        bottomLeftRadius: width / 2
                        topLeftRadius: 1
                        topRightRadius: 1
                        color: Hex.witchfire
                    }
                }

                Words {
                    text: Math.floor(rite.shownXp - rite.levelFloor) + " / " + (rite.levelCeil - rite.levelFloor) + " souls"
                        + "  ·  " + (Services.LockStats.liveStreak === 1 ? "a night's vigil" : Services.LockStats.liveStreak + " nights' vigil")
                        + "  ·  " + Services.LockStats.achievements.length + "/" + Services.LockStats.achievementDefs.length + " pages of the grimoire"
                    font.pixelSize: 15 * rite.sc
                    color: Hex.alpha(Hex.boneLight, 0.62)
                }
            }
        }

        // The dance of the dead, bottom centre.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: 40 * rite.sc
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 58 * rite.sc
            spacing: 12 * rite.sc
            visible: Services.Media.activePlayer !== null

            Repeater {
                // Static model: only the icon follows play/pause.
                model: ["previous", "playPause", "next"]

                Glyph {
                    id: mediaKey
                    required property string modelData
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData === "playPause" ? (Services.Media.isPlaying ? "pause" : "play_arrow") : modelData === "previous" ? "skip_previous" : "skip_next"
                    filled: true
                    font.pixelSize: 20 * rite.sc
                    color: mediaArea.containsMouse ? Hex.witchfire : Hex.alpha(Hex.boneLight, 0.75)

                    MouseArea {
                        id: mediaArea
                        anchors.fill: parent
                        anchors.margins: -6 * rite.sc
                        enabled: !rite.still
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Services.Media[mediaKey.modelData]()
                    }
                }
            }

            Words {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 460 * rite.sc)
                elide: Text.ElideRight
                text: "the dead dance to " + Services.Media.title + (Services.Media.artist ? ", by " + Services.Media.artist : "")
                font.pixelSize: 17 * rite.sc
                font.italic: true
            }
        }

        // The last rites, bottom right: hold one to perform it.
        Row {
            anchors.right: parent.right
            anchors.rightMargin: rite.edge
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 42 * rite.sc
            spacing: 22 * rite.sc

            Repeater {
                model: [
                    { label: "sleep", icon: "bedtime", act: "suspend" },
                    { label: "rise again", icon: "restart_alt", act: "reboot" },
                    { label: "into the dark", icon: "power_settings_new", act: "poweroff" }
                ]

                Column {
                    id: rune
                    required property var modelData
                    spacing: 6 * rite.sc

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 54 * rite.sc
                        height: width

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: runeHold.containsMouse ? "#1d1719" : "#110d0f"
                            border.width: Math.max(1, 1.5 * rite.sc)
                            border.color: Hex.alpha(Hex.boneLight, 0.75)
                        }

                        // Held: the witchfire runs round it.
                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            visible: runeHold.progress > 0

                            ShapePath {
                                fillColor: "transparent"
                                strokeColor: Hex.witchfire
                                strokeWidth: 3 * rite.sc
                                capStyle: ShapePath.RoundCap

                                PathAngleArc {
                                    centerX: 27 * rite.sc
                                    centerY: 27 * rite.sc
                                    radiusX: 22 * rite.sc
                                    radiusY: 22 * rite.sc
                                    startAngle: -90
                                    sweepAngle: 360 * runeHold.progress
                                }
                            }
                        }

                        Glyph {
                            anchors.centerIn: parent
                            text: rune.modelData.icon
                            font.pixelSize: 21 * rite.sc
                            color: Hex.boneLight
                        }

                        HoldArea {
                            id: runeHold
                            anchors.fill: parent
                            enabled: !rite.still
                            onConfirmed: rite.ctx[rune.modelData.act]()
                        }
                    }

                    Words {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: rune.modelData.label
                        font.pixelSize: 15 * rite.sc
                        font.italic: true
                        color: Hex.alpha(Hex.boneLight, 0.7)
                    }
                }
            }
        }
    }

    // ── The desktop, burning away ────────────────────────────────────
    CaptureImage {
        id: capture
        source: rite.shot
        imageWidth: rite.width
        imageHeight: rite.height
    }

    ShaderEffect {
        anchors.fill: parent
        visible: capture.ready && rite.opening < 1

        property variant source: capture.image
        property real itemWidth: width
        property real itemHeight: height
        property real progress: rite.opening
        property color fireColor: Hex.witchfire
        property color hotColor: Hex.flameHi

        fragmentShader: Qt.resolvedUrl("../../../../shaders/lock_burn.frag.qsb")
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        visible: !capture.ready && opacity > 0
        opacity: 1 - rite.opening
    }

    // ── Choreography ─────────────────────────────────────────────────
    ParallelAnimation {
        id: intro
        SequentialAnimation {
            PauseAnimation { duration: 60 }
            NumberAnimation { target: rite; property: "opening"; from: 0; to: 1; duration: 1300; easing.type: Easing.InOutSine }
        }
        SequentialAnimation {
            PauseAnimation { duration: 900 }
            NumberAnimation { target: rite; property: "uiIn"; from: 0; to: 1; duration: 550; easing.type: Easing.OutCubic }
        }
    }

    // The page un-burns over the desktop: the last frame is the desktop
    // exactly.
    ParallelAnimation {
        id: outro
        NumberAnimation { target: rite; property: "uiIn"; to: 0; duration: 260 }
        SequentialAnimation {
            PauseAnimation { duration: 120 }
            NumberAnimation { target: rite; property: "opening"; to: 0; duration: 950; easing.type: Easing.InOutSine }
        }
    }

    ParallelAnimation {
        id: deniedFx
        SequentialAnimation {
            NumberAnimation { target: rite; property: "shakeX"; to: -10 * rite.sc; duration: 50 }
            NumberAnimation { target: rite; property: "shakeX"; to: 8 * rite.sc; duration: 70 }
            NumberAnimation { target: rite; property: "shakeX"; to: -4 * rite.sc; duration: 70 }
            NumberAnimation { target: rite; property: "shakeX"; to: 0; duration: 80 }
        }
        SequentialAnimation {
            NumberAnimation { target: rite; property: "gust"; to: 1; duration: 120; easing.type: Easing.OutCubic }
            PauseAnimation { duration: 500 }
            NumberAnimation { target: rite; property: "gust"; to: 0; duration: 1100; easing.type: Easing.InOutSine }
        }
    }

    ParallelAnimation {
        id: grantFx
        SequentialAnimation {
            PauseAnimation { duration: 250 }
            NumberAnimation { target: rite; property: "flare"; from: 0; to: 1; duration: 600; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 350 }
            NumberAnimation { target: rite; property: "rewardIn"; from: 0; to: 1; duration: 750 }
        }
    }

    SequentialAnimation {
        id: soulsFill
        PauseAnimation { duration: 450 }
        NumberAnimation {
            target: rite
            property: "shownXp"
            to: rite.reward ? rite.reward.xpAfter : 0
            duration: 800
            easing.type: Easing.InOutCubic
        }
        PropertyAction { target: rite; property: "rewarding"; value: false }
    }

    NumberAnimation {
        id: promoteFx
        target: rite
        property: "promote"
        from: 0
        to: 1
        duration: 300
    }
}
