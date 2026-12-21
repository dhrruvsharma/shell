import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Services.Mpris
import qs.services
import qs.colors
import qs.components
import qs.Core

Item {
    id: root
    property string monitorName: ""

    // Its width: as set in the bar settings while the bar lies along the
    // top or bottom, else 200. A title that doesn't fit scrolls through
    // (components/MarqueeText) on hover, always or never, as set there too.
    property int maxWidth: (!BarLayout.vertical && BarSettings.widthOf("media")) || BarSettings.autoWidths.media

    property var media: Media
    // Show playing media or a paused track that can be resumed.
    readonly property string trackTitle: media.title.trim()
    readonly property string displayTitle: trackTitle || media.currentPlayerName || "Playing"

    visible: BarSettings.shown("media")
        && media.activePlayer !== null
        && (media.isPlaying
            || (media.activePlayer.playbackState === MprisPlaybackState.Paused
                && trackTitle.length > 0))

    // The capsule lies along the bar. On a standing bar it is turned on its
    // side (reading up a left bar and down a right one, the tops of the
    // letters to the screen's edge) and this item swaps width and height to
    // match.
    readonly property bool vertical: BarLayout.vertical
    readonly property real length: Math.min(pill.implicitWidth, maxWidth)
    implicitWidth: vertical ? 22 : length
    implicitHeight: vertical ? length : 22

    Item {
        id: capsule
        anchors.centerIn: parent
        width: root.length
        height: 22
        rotation: !root.vertical ? 0 : BarLayout.atLeft ? -90 : 90

        Rectangle {
            id: pill
            anchors.fill: parent

            // Monsoon water lens (Omarchy test branch).
            // The media capsule rotates as before on vertical bars; this
            // local effect follows it, independent of monitor or edge.
            layer.enabled: DesktopTheme.theme === "monsoon" && root.visible
                && pill.width >= 86 && pill.height >= 18
            layer.effect: MonsoonWaterLens {
                surfaceSize: Qt.vector2d(pill.width, pill.height)
                lensPosition: 0.68
            }

            // Desktop themes restyle the capsule; the HUD theme's is a chamfered
            // frame, Neon Noir's a cut-corner one, Art Deco's steps in at the
            // corners, Cathedral's is cusped, Broadsheet's ruled, Wasteland's
            // riveted, Observatory's graduated, Abyss's lit from below,
            // Devaloka's bordered like a sari, Siege's cut into battlements,
            // Sekiro's tapered like the posture gauge and Grimoire's grown
            // over with thorns at its ends.
            readonly property var look: DesktopTheme.look
            readonly property bool hud: look.shape === "chamfer"
            readonly property bool neon: look.shape === "neon"
            readonly property bool deco: look.shape === "deco"
            readonly property bool cusp: look.shape === "cusp"
            readonly property bool crenel: look.shape === "crenel"
            readonly property bool posture: look.shape === "posture"
            readonly property bool framed: hud || neon || deco || cusp || crenel || posture
            // On the bar as one strip, or floating, it lies flat on the
            // band, washed with its text's colour under the pointer, as the
            // widgets are.
            readonly property bool flat: BarSettings.flat
            radius: DesktopTheme.radius(look, height / 2, height)
            topLeftRadius: DesktopTheme.corner(look, radius, 0)
            topRightRadius: DesktopTheme.corner(look, radius, 1)
            bottomRightRadius: DesktopTheme.corner(look, radius, 2)
            bottomLeftRadius: DesktopTheme.corner(look, radius, 3)
            // Its colours are the bar settings' (services/BarSettings), as
            // the widgets' are.
            border.width: flat || framed || look.shape === "print" ? 0 : look.border || (BarSettings.outline ? 1 : 0)
            border.color: look.border ? DesktopTheme.borderColor(look) : BarSettings.outlineColor
            color: flat ? (mouseArea.containsMouse ? BarSettings.wash : Colors.withAlpha(BarSettings.wash, 0)) : framed ? "transparent" : BarSettings.capsule

            Behavior on color {
                enabled: pill.flat
                ColorAnimation {
                    duration: 140
                }
            }

            clip: true

            // Only the theme's own capsule is built: every theme's, hidden,
            // were half a dozen shapes re-traced as the title changed width.
            Loader {
                anchors.fill: parent
                active: !pill.flat
                sourceComponent: ({
                    chamfer: hudCapsule,
                    neon: neonCapsule,
                    deco: decoCapsule,
                    cusp: cuspCapsule,
                    crenel: crenelCapsule,
                    posture: postureCapsule,
                    thorn: thornCapsule,
                    print: printCapsule,
                    plate: plateCapsule,
                    scale: scaleCapsule,
                    zari: zariCapsule,
                    lume: lumeCapsule
                })[pill.look.shape] ?? null
            }

            Component {
                id: hudCapsule

                HudFrame {
                    fill: BarSettings.capsule
                }
            }

            Component {
                id: neonCapsule

                NeonFrame {
                    cut: 9
                    fill: BarSettings.capsule
                    glow: 0.5
                }
            }

            Component {
                id: decoCapsule

                DecoFrame {
                    cut: 4
                    steps: 2
                    fill: BarSettings.capsule
                    stroke: DesktopTheme.borderColor(pill.look)
                }
            }

            Component {
                id: cuspCapsule

                CuspFrame {
                    cut: 8
                    fill: BarSettings.capsule
                    stroke: DesktopTheme.borderColor(pill.look)
                }
            }

            Component {
                id: crenelCapsule

                CrenelFrame {
                    merlon: 8
                    depth: 3.5
                    fill: BarSettings.capsule
                    stroke: DesktopTheme.borderColor(pill.look)
                }
            }

            Component {
                id: postureCapsule

                PostureFrame {
                    taper: 11
                    fill: BarSettings.capsule
                    stroke: DesktopTheme.borderColor(pill.look)
                    tick: 3
                }
            }

            // Grimoire: the briar has grown in over its ends (it clips what's
            // drawn past it, so the thorns grow inwards, clear of the title).
            Component {
                id: thornCapsule

                Item {
                    Repeater {
                        model: [[-1, 0], [1, 0], [-1, 1], [1, 1]]

                        Thorns {
                            required property var modelData
                            readonly property bool far: modelData[1] === 1
                            x: far ? pill.width - width - pill.radius - 2 : pill.radius + 2
                            y: modelData[0] < 0 ? pill.height : 0
                            width: 22
                            dir: modelData[0]
                            pitch: 9
                            size: 2.6
                            seed: modelData[0] * 3 + modelData[1] * 7 + 1
                            color: DesktopTheme.borderColor(pill.look)
                        }
                    }
                }
            }

            Component {
                id: printCapsule

                Item {
                    Rectangle {
                        width: parent.width
                        height: 2
                        color: DesktopTheme.borderColor(pill.look)
                    }

                    Rectangle {
                        y: parent.height - 1
                        width: parent.width
                        height: 1
                        color: DesktopTheme.borderColor(pill.look)
                    }
                }
            }

            Component {
                id: plateCapsule

                Item {
                    Repeater {
                        model: 2

                        Rivet {
                            required property int index
                            size: 5
                            x: index === 0 ? 3 : pill.width - width - 3
                            y: (pill.height - height) / 2
                        }
                    }
                }
            }

            Component {
                id: scaleCapsule

                Item {
                    ScaleTicks {
                        x: 6
                        y: pill.height - height - 1
                        width: pill.width - 12
                        height: 4
                        up: true
                        step: 4
                        major: 5
                        minorLength: 1.5
                        majorLength: 3.5
                        color: DesktopTheme.borderColor(pill.look)
                        opacity: 0.8
                    }
                }
            }

            Component {
                id: zariCapsule

                Item {
                    TempleBorder {
                        x: pill.radius
                        y: pill.height - height - 1
                        width: pill.width - 2 * pill.radius
                        height: 3.5
                        step: 5
                        rule: 0
                        color: DesktopTheme.borderColor(pill.look)
                    }
                }
            }

            Component {
                id: lumeCapsule

                Item {
                    Rectangle {
                        x: pill.radius
                        y: pill.height - 4
                        width: pill.width - 2 * pill.radius
                        height: 2
                        radius: 1
                        color: Colors.withAlpha(DesktopTheme.accent2, 0.85)
                    }
                }
            }

            implicitWidth: row.implicitWidth + 20

            RowLayout {
                id: row

                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                    leftMargin: 10
                    rightMargin: 10
                }

                spacing: 8
                z: 1

                // On the strip, a note before the title in the glyph colour,
                // as the widgets have their glyphs.
                StyledText {
                    id: note
                    visible: pill.flat
                    text: Icons.music
                    color: BarSettings.glyph
                    font.pixelSize: 15
                    Layout.alignment: Qt.AlignVCenter
                }

                MarqueeText {
                    Layout.fillWidth: true
                    Layout.preferredWidth: root.maxWidth - 20 - (note.visible ? note.implicitWidth + row.spacing : 0)
                    Layout.preferredHeight: implicitHeight
                    text: media.artist
                        ? root.displayTitle + " — " + media.artist
                        : root.displayTitle
                    color: BarSettings.ink
                    font.pixelSize: 15
                    gap: 50
                    mode: BarSettings.overflow
                    speed: BarSettings.scrollPxPerSecond
                    hovered: mouseArea.containsMouse
                }
            }

            // The media panel, on a click or on hover (services/Opening).
            MouseArea {
                id: mouseArea
                onClicked: Opening.clicked("media", null, root.monitorName)
                onEntered: Opening.entered("media", null, root.monitorName)
                onExited: Opening.left("media", root.monitorName)
                anchors.fill: parent
                z: 2
                hoverEnabled: true
            }
        }
    }
}