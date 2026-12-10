pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.modules.lock
import qs.modules.lock.themes.grimoire
import qs.modules.lock.themes.observatory
import qs.services as Services

// Grimoire desktop theme, over the wallpaper: ash caught in the air round
// the edges, a few embers of witchfire rising from below, its haze and
// smoke along the foot and the dark pressing in from the corners
// (shaders/desktop_grimoire.frag); bottom left, a black candle burning
// down as your battery (guttering when it's low, fresh wax pouring while
// it charges), with your name and your circle in the art; bottom right,
// the moon in its phase, its age, how long until the witching hour and
// the planet the day belongs to. It changes once a minute. See ThemeLayer.
Item {
    id: root

    property real boot: 1
    property date now: new Date()
    property real pxScale: 1

    readonly property real line: pxScale < 1 ? 1 / pxScale : 1
    readonly property var moon: Hex.moonAt(now)
    readonly property var hour: Hex.hourAt(now)

    // The candle: your battery (whole, and steady, where there is none).
    readonly property bool hasBattery: Services.Battery.percentage > 0 || Services.Battery.charging
    readonly property real remaining: hasBattery ? Math.max(0, Math.min(1, Services.Battery.percentage / 100)) : 1
    readonly property bool charging: hasBattery && Services.Battery.charging
    readonly property bool low: hasBattery && !charging && remaining <= 0.2
    readonly property string candleWords: !hasBattery ? "the candle · burning steady"
        : Services.Battery.full ? "the candle · whole"
        : charging ? "the candle · " + Math.round(remaining * 100) + "% · new wax pouring"
        : low ? "the candle · " + Math.round(remaining * 100) + "% · guttering"
        : "the candle · " + Math.round(remaining * 100) + "% left"

    ShaderEffect {
        anchors.fill: parent

        property real itemWidth: width
        property real itemHeight: height
        property real boot: root.boot
        property real lineScale: root.line
        property real drift: 0
        property real chrome: 1
        property real unit: 1
        property color ashColor: "#b3aca4"
        property color fireColor: Hex.witchfire
        property color smokeColor: "#2a2427"

        fragmentShader: Qt.resolvedUrl("../../shaders/desktop_grimoire.frag.qsb")
    }

    // ── The candle, bottom left ─────────────────────────────────────────
    Item {
        id: altar
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 40 + Services.BarLayout.reserveLeft
        anchors.bottomMargin: 40 + Services.BarLayout.reserveBottom
        width: candle.width + 14 + words.implicitWidth
        height: candle.height
        opacity: LockTheme.seg(root.boot, 0.25, 0.8)
        transform: Translate { y: (1 - LockTheme.seg(root.boot, 0.25, 0.8)) * 14 }

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "black"
            shadowOpacity: 0.85
            shadowBlur: 0.55
            blurMax: 18
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 2
        }

        Candle {
            id: candle
            width: 72
            height: 196
            bodyWidth: 25
            burn: root.remaining
            gutter: root.low ? 1 - root.remaining / 0.2 : 0
            alive: false
        }

        Column {
            id: words
            anchors.left: candle.right
            anchors.leftMargin: 14
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            spacing: 2

            Text {
                text: Hex.cap(Hex.userName)
                font.family: Hex.display
                font.pixelSize: 30
                color: Hex.boneLight
            }

            Text {
                text: "a " + Hex.rank(Services.LockStats.level) + " of the " + Clocks.ordinal(Services.LockStats.level) + " circle"
                font.family: Hex.book
                font.italic: true
                font.pixelSize: 15
                color: Hex.alpha(Hex.boneLight, 0.8)
            }

            Text {
                topPadding: 4
                text: root.candleWords.toUpperCase()
                font.family: Hex.book
                font.pixelSize: 11
                font.letterSpacing: 1.8
                color: root.low ? Hex.danger : Hex.alpha(Hex.boneLight, 0.62)
            }
        }
    }

    // ── The moon, bottom right ──────────────────────────────────────────
    Item {
        id: almanac
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 44 + Services.BarLayout.reserveRight
        anchors.bottomMargin: 44 + Services.BarLayout.reserveBottom
        width: lore.implicitWidth + 16 + orb.width
        height: Math.max(lore.implicitHeight, orb.height)
        opacity: LockTheme.seg(root.boot, 0.4, 1)

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "black"
            shadowOpacity: 0.85
            shadowBlur: 0.6
            blurMax: 20
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 2
        }

        Column {
            id: lore
            anchors.right: orb.left
            anchors.rightMargin: 16
            anchors.bottom: parent.bottom
            spacing: 2

            Text {
                anchors.right: parent.right
                text: root.moon.name
                font.family: Hex.display
                font.pixelSize: 32
                color: Hex.boneLight
            }

            Text {
                anchors.right: parent.right
                text: "The moon is " + Math.floor(root.moon.age) + (Math.floor(root.moon.age) === 1 ? " day" : " days") + " old, " + Math.round(root.moon.illum * 100) + "% lit"
                font.family: Hex.book
                font.pixelSize: 15
                color: Hex.alpha(Hex.boneLight, 0.85)
            }

            Text {
                anchors.right: parent.right
                text: Hex.witching(root.now)
                font.family: Hex.book
                font.italic: true
                font.pixelSize: 15
                color: root.now.getHours() === 0 ? Hex.witchfire : Hex.alpha(Hex.boneLight, 0.72)
            }

            Text {
                anchors.right: parent.right
                topPadding: 4
                text: (Qt.formatDate(root.now, "dddd") + "  ·  the day of " + Hex.planets[Hex.dayRulers[root.now.getDay()]].the).toUpperCase()
                font.family: Hex.book
                font.pixelSize: 11
                font.letterSpacing: 1.8
                color: Hex.alpha(Hex.boneLight, 0.62)
            }
        }

        // The moon, lit in bone, its dark side the night's.
        Orb {
            id: orb
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -14
            width: 104
            height: 104
            illum: root.moon.illum
            waxing: root.moon.waxing
            lightColor: "#e6dcc6"
            darkColor: "#141013"
            glow: 0.8
        }
    }
}
