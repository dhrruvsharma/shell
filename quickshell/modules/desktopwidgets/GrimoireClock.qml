pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.components
import qs.modules.desktoptheme
import qs.modules.lock.themes.grimoire

// Grimoire clock face: a dial of the planetary hours, ringed with thorns.
// Round its rim the day's 24 unequal hours as they fall today: twelve of
// daylight between sunrise and sunset (in bone) and twelve of night (in
// ink), so a winter's day is a short arc and its night a long one, each
// marked with the sign of the planet that rules it, the hour you're in
// lit in witchfire; in its middle the star of the seven planets, the
// heptagram, its points in the Chaldean order (following its lines from
// any planet gives the days of the week in order), the day's planet lit;
// a needle on the time (noon at the top, midnight at the foot). Beside it
// the time in Pirata One, the hour and what the old books of magic bid
// you do in it, the date, and when the hour turns.
Item {
    id: root

    property date now: new Date()
    readonly property var hm: Qt.formatDateTime(now, "h:mm AP").split(" ")
    readonly property var hour: Hex.hourAt(now)
    readonly property var ruler: Hex.planets[hour.ruler]

    implicitWidth: body.implicitWidth
    implicitHeight: body.implicitHeight

    // Where a moment falls on the dial, in degrees: 0 up (noon), clockwise.
    function angleOf(t) {
        const d = new Date(t);
        return ((d.getHours() + d.getMinutes() / 60 + d.getSeconds() / 3600) * 15 + 180) % 360;
    }

    Row {
        id: body
        spacing: 26

        Item {
            id: dial
            anchors.verticalCenter: parent.verticalCenter
            width: 240
            height: 240

            readonly property real c: width / 2
            readonly property real rim: 104
            readonly property real outer: 98
            readonly property real inner: 74
            readonly property real star: 46

            // The 24 hours: where each starts on the dial and how far it
            // runs, its planet, and whether it's daylight.
            readonly property var hours: {
                const h = root.hour;
                const rise = h.rise.getTime(), set = h.set.getTime(), rise2 = h.nextRise.getTime();
                const ds = (set - rise) / 12, ns = (rise2 - set) / 12;
                const out = [];
                for (let i = 0; i < 24; i++) {
                    const day = i < 12;
                    const span = day ? ds : ns;
                    const t0 = day ? rise + i * ds : set + (i - 12) * ns;
                    out.push({ index: i, from: root.angleOf(t0), sweep: span / 3600000 * 15, ruler: Hex.rulerOf(h.dayRuler, i), day: day });
                }
                return out;
            }

            layer.enabled: true
            layer.samples: 4
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "black"
                shadowOpacity: 0.75
                shadowBlur: 0.7
                blurMax: 24
                shadowHorizontalOffset: 1
                shadowVerticalOffset: 3
            }

            // The ground: black vellum.
            Rectangle {
                anchors.centerIn: parent
                width: 2 * dial.rim
                height: width
                radius: width / 2
                color: Hex.vellum
            }

            // The briar round the rim.
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: "transparent"
                    fillColor: Hex.alpha(Hex.bone, 0.75)
                    PathSvg { path: ThemeShapes.thornRing(dial.c, dial.c, dial.rim - 0.5, 26, 9, 4, 1, 0) }
                }

                ShapePath {
                    strokeColor: Hex.alpha(Hex.bone, 0.7)
                    strokeWidth: 1.4
                    fillColor: "transparent"

                    PathAngleArc {
                        centerX: dial.c
                        centerY: dial.c
                        radiusX: dial.rim
                        radiusY: dial.rim
                        startAngle: 0
                        sweepAngle: 360
                    }
                }
            }

            // The hours.
            Repeater {
                model: dial.hours

                Shape {
                    id: sector
                    required property var modelData
                    readonly property bool now: modelData.index === root.hour.index
                    readonly property real a0: modelData.from - 90
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: Hex.alpha(Hex.bone, 0.3)
                        strokeWidth: 1
                        fillColor: sector.now ? Hex.alpha(Hex.witchfire, 0.5) : sector.modelData.day ? Hex.alpha(Hex.bone, 0.24) : Hex.alpha(Hex.ink, 0.75)

                        PathAngleArc {
                            centerX: dial.c
                            centerY: dial.c
                            radiusX: dial.outer
                            radiusY: dial.outer
                            startAngle: sector.a0
                            sweepAngle: sector.modelData.sweep
                            moveToStart: true
                        }
                        PathAngleArc {
                            centerX: dial.c
                            centerY: dial.c
                            radiusX: dial.inner
                            radiusY: dial.inner
                            startAngle: sector.a0 + sector.modelData.sweep
                            sweepAngle: -sector.modelData.sweep
                            moveToStart: false
                        }
                        PathLine {
                            x: dial.c + dial.outer * Math.cos(sector.a0 * Math.PI / 180)
                            y: dial.c + dial.outer * Math.sin(sector.a0 * Math.PI / 180)
                        }
                    }
                }
            }

            // Each hour's planet.
            Repeater {
                model: dial.hours

                Text {
                    required property var modelData
                    readonly property bool now: modelData.index === root.hour.index
                    readonly property real mid: (modelData.from + modelData.sweep / 2 - 90) * Math.PI / 180
                    x: dial.c + (dial.inner + dial.outer) / 2 * Math.cos(mid) - width / 2
                    y: dial.c + (dial.inner + dial.outer) / 2 * Math.sin(mid) - height / 2
                    text: Hex.planets[modelData.ruler].glyph
                    font.family: Hex.symbols
                    font.pixelSize: modelData.sweep < 11 ? 10 : 12
                    color: now ? Hex.flameHi : modelData.day ? Hex.alpha(Hex.boneLight, 0.85) : Hex.alpha(Hex.boneLight, 0.55)
                }
            }

            // The heptagram, the seven in the Chaldean order round it.
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: Hex.alpha(Hex.bone, 0.55)
                    strokeWidth: 1.1
                    fillColor: "transparent"
                    joinStyle: ShapePath.MiterJoin

                    PathPolyline {
                        path: {
                            const pts = [];
                            for (let k = 0; k <= 7; k++) {
                                const a = (-90 + ((k * 3) % 7) * 360 / 7) * Math.PI / 180;
                                pts.push(Qt.point(dial.c + dial.star * Math.cos(a), dial.c + dial.star * Math.sin(a)));
                            }
                            return pts;
                        }
                    }
                }

                ShapePath {
                    strokeColor: Hex.alpha(Hex.bone, 0.25)
                    strokeWidth: 1
                    fillColor: "transparent"

                    PathAngleArc {
                        centerX: dial.c
                        centerY: dial.c
                        radiusX: dial.inner - 4
                        radiusY: dial.inner - 4
                        startAngle: 0
                        sweepAngle: 360
                    }
                }
            }

            Repeater {
                model: 7

                Item {
                    id: point
                    required property int index
                    readonly property bool day: index === root.hour.dayRuler
                    readonly property bool hourly: index === root.hour.ruler
                    readonly property real a: (-90 + index * 360 / 7) * Math.PI / 180
                    readonly property real r: dial.star + 12
                    x: dial.c + r * Math.cos(a) - width / 2
                    y: dial.c + r * Math.sin(a) - height / 2
                    width: 18
                    height: 18

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        visible: point.hourly
                        color: Hex.alpha(Hex.witchfire, 0.22)
                        border.width: 1
                        border.color: Hex.alpha(Hex.witchfire, 0.8)
                    }

                    Text {
                        anchors.centerIn: parent
                        text: Hex.planets[point.index].glyph
                        font.family: Hex.symbols
                        font.pixelSize: 12
                        color: point.day || point.hourly ? Hex.flameHi : Hex.alpha(Hex.boneLight, 0.7)
                    }
                }
            }

            // The needle on the time.
            Item {
                anchors.fill: parent
                rotation: root.angleOf(root.now.getTime())

                Rectangle {
                    x: dial.c - 0.75
                    y: dial.c - dial.rim + 6
                    width: 1.5
                    height: dial.rim - 6 - 9
                    color: Hex.witchfire
                }

                // A tip like a thorn, just inside the rim.
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: Hex.witchfire
                        startX: dial.c
                        startY: dial.c - dial.rim + 1
                        PathLine { x: dial.c + 4; y: dial.c - dial.rim + 11 }
                        PathLine { x: dial.c; y: dial.c - dial.rim + 8 }
                        PathLine { x: dial.c - 4; y: dial.c - dial.rim + 11 }
                        PathLine { x: dial.c; y: dial.c - dial.rim + 1 }
                    }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 9
                height: 9
                radius: 4.5
                color: Hex.vellum
                border.width: 1.5
                border.color: Hex.witchfire
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "black"
                shadowOpacity: 0.8
                shadowBlur: 0.8
                blurMax: 28
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 2
            }

            Row {
                spacing: 10

                Text {
                    id: time
                    text: root.hm[0]
                    font.family: Hex.display
                    font.pixelSize: 84
                    color: Hex.boneLight
                }

                Text {
                    anchors.baseline: time.baseline
                    text: (root.hm[1] ?? "").toLowerCase().split("").join(".") + "."
                    font.family: Hex.caps
                    font.pixelSize: 22
                    color: Hex.witchfire
                }
            }

            Text {
                text: "The hour of " + root.ruler.the + ", " + Hex.hourName(root.hour).replace(" hour", "")
                font.family: Hex.book
                font.italic: true
                font.pixelSize: 21
                color: Hex.witchfire
            }

            Text {
                text: "for " + root.ruler.works
                font.family: Hex.book
                font.italic: true
                font.pixelSize: 17
                color: Hex.alpha(Hex.boneLight, 0.78)
            }

            Text {
                topPadding: 6
                text: Hex.date(root.now)
                font.family: Hex.book
                font.pixelSize: 18
                color: Hex.boneLight
            }

            Text {
                topPadding: 3
                text: (Hex.planets[root.hour.dayRuler].name + "'s day  ·  the hour turns at " + Qt.formatTime(root.hour.end, "h:mm ap")).toUpperCase()
                font.family: Hex.caps
                font.pixelSize: 13
                font.letterSpacing: 2
                color: Hex.alpha(Hex.boneLight, 0.7)
            }
        }
    }
}
