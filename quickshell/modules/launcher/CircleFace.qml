pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.colors
import qs.components
import qs.modules.lock.themes.grimoire

// Grimoire's wheel: a summoning circle chalked in bone on black. A double
// ring with the names of the seven planets written round between its
// lines, each after its sign; inside it the heptagram of the planets with
// a flame of witchfire burning at each of its points; briar grown round
// the outside of the ring. All of it turns with the apps. The pointer is
// a ritual knife laid from the circle's edge to the chosen app's name, its
// blade lit along its edge by the witchfire, the name over a glow of it.
Item {
    id: face

    required property LauncherDial dial

    readonly property real r: dial.radius
    readonly property color bone: Hex.boneLight
    readonly property color fire: dial.accent

    // The words round the ring: each planet's sign, then its Latin name,
    // a letter at a time, over and over to fill the ring.
    readonly property var names: ["SATVRNVS", "IVPITER", "MARS", "SOL", "VENVS", "MERCVRIVS", "LVNA"]
    readonly property real band: r * 0.865
    readonly property real letter: Math.max(13, r * 0.042)
    readonly property var writing: {
        const one = [];
        for (let i = 0; i < 7; i++) {
            one.push({ t: Hex.planets[i].glyph, sign: true });
            for (const ch of names[i])
                one.push({ t: ch, sign: false });
            one.push({ t: " ", sign: false });
        }
        // As many rounds as fill the ring at this size, spread evenly.
        const room = 2 * Math.PI * face.band / (face.letter * 0.92);
        const rounds = Math.max(1, Math.floor(room / one.length));
        let out = [];
        for (let k = 0; k < rounds; k++)
            out = out.concat(one);
        return out;
    }

    // ── The circle ───────────────────────────────────────────────────────────

    Item {
        id: disc
        x: face.dial.cx - face.r
        y: face.dial.cy - face.r
        width: face.r * 2
        height: width
        rotation: face.dial.turn

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            // The ground: black, a little lighter towards the middle.
            ShapePath {
                strokeColor: "#050405"
                strokeWidth: 1.5
                fillGradient: RadialGradient {
                    centerX: face.r
                    centerY: face.r
                    centerRadius: face.r
                    focalX: face.r
                    focalY: face.r
                    GradientStop { position: 0; color: "#1d1719" }
                    GradientStop { position: 0.75; color: "#120e10" }
                    GradientStop { position: 1; color: "#0a0809" }
                }

                PathAngleArc {
                    centerX: face.r
                    centerY: face.r
                    radiusX: face.r - 1
                    radiusY: face.r - 1
                    startAngle: 0
                    sweepAngle: 360
                }
            }

            // The briar round the outside of the ring.
            ShapePath {
                strokeColor: "transparent"
                fillColor: Colors.withAlpha(face.bone, 0.5)
                PathSvg { path: ThemeShapes.thornRing(face.r, face.r, face.r * 0.93, Math.round(face.r / 9), Math.max(6, face.r * 0.024), 11, 1, 3) }
            }

            // The ring's two lines, the words between them; a third, finer,
            // inside, and the circle the star stands in.
            ShapePath {
                fillColor: "transparent"
                strokeColor: Colors.withAlpha(face.bone, 0.85)
                strokeWidth: 2

                PathAngleArc {
                    centerX: face.r
                    centerY: face.r
                    radiusX: face.r * 0.93
                    radiusY: face.r * 0.93
                    startAngle: 0
                    sweepAngle: 360
                }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: Colors.withAlpha(face.bone, 0.7)
                strokeWidth: 1.4

                PathAngleArc {
                    centerX: face.r
                    centerY: face.r
                    radiusX: face.r * 0.8
                    radiusY: face.r * 0.8
                    startAngle: 0
                    sweepAngle: 360
                }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: Colors.withAlpha(face.bone, 0.3)
                strokeWidth: 1

                PathAngleArc {
                    centerX: face.r
                    centerY: face.r
                    radiusX: face.r * 0.775
                    radiusY: face.r * 0.775
                    startAngle: 0
                    sweepAngle: 360
                }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: Colors.withAlpha(face.bone, 0.55)
                strokeWidth: 1.4
                joinStyle: ShapePath.MiterJoin

                PathPolyline {
                    path: {
                        const pts = [];
                        for (let k = 0; k <= 7; k++) {
                            const a = (-90 + ((k * 3) % 7) * 360 / 7) * Math.PI / 180;
                            pts.push(Qt.point(face.r + face.r * 0.7 * Math.cos(a), face.r + face.r * 0.7 * Math.sin(a)));
                        }
                        return pts;
                    }
                }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: Colors.withAlpha(face.bone, 0.3)
                strokeWidth: 1

                PathAngleArc {
                    centerX: face.r
                    centerY: face.r
                    radiusX: face.r * 0.27
                    radiusY: face.r * 0.27
                    startAngle: 0
                    sweepAngle: 360
                }
            }
        }

        // The words of the ring, a letter at a time, upright to the
        // circle.
        Repeater {
            model: face.writing

            Text {
                required property var modelData
                required property int index
                readonly property real deg: index * 360 / face.writing.length - 90
                x: face.r + Math.cos(deg * Math.PI / 180) * face.band - width / 2
                y: face.r + Math.sin(deg * Math.PI / 180) * face.band - height / 2
                rotation: deg + 90
                text: modelData.t
                font.family: modelData.sign ? Hex.symbols : Hex.arcane
                font.pixelSize: modelData.sign ? face.letter * 1.05 : face.letter
                color: modelData.sign ? Colors.withAlpha(face.fire, 0.9) : Colors.withAlpha(face.bone, 0.72)
            }
        }

        // A flame at each of the star's points, and the planet's sign
        // inside it.
        Repeater {
            model: 7

            Item {
                id: point
                required property int index
                readonly property real a: (-90 + index * 360 / 7) * Math.PI / 180
                readonly property real s: Math.max(16, face.r * 0.06)
                x: face.r + Math.cos(a) * face.r * 0.7 - width / 2
                y: face.r + Math.sin(a) * face.r * 0.7 - height / 2
                width: s * 3
                height: s * 3
                rotation: index * 360 / 7

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: "transparent"
                        fillGradient: RadialGradient {
                            centerX: point.width / 2
                            centerY: point.height / 2
                            centerRadius: point.s * 1.45
                            focalX: point.width / 2
                            focalY: point.height / 2
                            GradientStop { position: 0; color: Colors.withAlpha(face.fire, 0.45) }
                            GradientStop { position: 1; color: Colors.withAlpha(face.fire, 0) }
                        }

                        PathAngleArc {
                            centerX: point.width / 2
                            centerY: point.height / 2
                            radiusX: point.s * 1.45
                            radiusY: point.s * 1.45
                            startAngle: 0
                            sweepAngle: 360
                        }
                    }

                    // The flame: a drop pointing out from the middle.
                    ShapePath {
                        strokeColor: "transparent"
                        fillGradient: LinearGradient {
                            x1: 0
                            y1: point.height / 2 + point.s * 0.3
                            x2: 0
                            y2: point.height / 2 - point.s * 0.9
                            GradientStop { position: 0; color: Hex.flameHi }
                            GradientStop { position: 1; color: face.fire }
                        }
                        startX: point.width / 2
                        startY: point.height / 2 - point.s * 0.95
                        PathQuad { x: point.width / 2 + point.s * 0.26; y: point.height / 2 + point.s * 0.12; controlX: point.width / 2 + point.s * 0.3; controlY: point.height / 2 - point.s * 0.35 }
                        PathArc { x: point.width / 2 - point.s * 0.26; y: point.height / 2 + point.s * 0.12; radiusX: point.s * 0.26; radiusY: point.s * 0.26; direction: PathArc.Clockwise }
                        PathQuad { x: point.width / 2; y: point.height / 2 - point.s * 0.95; controlX: point.width / 2 - point.s * 0.3; controlY: point.height / 2 - point.s * 0.35 }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height / 2 + point.s * 0.42
                    text: Hex.planets[point.index].glyph
                    font.family: Hex.symbols
                    font.pixelSize: point.s * 0.8
                    color: Colors.withAlpha(face.bone, 0.85)
                }
            }
        }
    }

    // The light of the flames on the chalk: warm from the near side,
    // staying put as it turns.
    Shape {
        x: disc.x
        y: disc.y
        width: disc.width
        height: disc.height
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: face.r * 1.8
                y1: face.r
                x2: face.r * 0.6
                y2: face.r
                GradientStop { position: 0; color: Colors.withAlpha(face.fire, 0.06) }
                GradientStop { position: 0.6; color: "transparent" }
                GradientStop { position: 1; color: Colors.withAlpha("black", 0.3) }
            }

            PathAngleArc {
                centerX: face.r
                centerY: face.r
                radiusX: face.r - 1
                radiusY: face.r - 1
                startAngle: 0
                sweepAngle: 360
            }
        }
    }

    // ── The knife ────────────────────────────────────────────────────────────

    // A glow of witchfire behind the name.
    Rectangle {
        x: face.dial.nameX - 28
        y: face.dial.nameY + face.dial.nameHeight * 0.18
        width: face.dial.nameWidth + 80
        height: face.dial.nameHeight * 0.7
        visible: face.dial.app !== null
        opacity: face.dial.nameShown
        radius: height / 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Colors.withAlpha(face.fire, 0.3) }
            GradientStop { position: 0.7; color: Colors.withAlpha(face.fire, 0.1) }
            GradientStop { position: 1; color: Colors.withAlpha(face.fire, 0) }
        }
    }

    Shape {
        id: knife

        readonly property real x0: face.dial.cx + face.r + 4
        readonly property real x1: face.dial.nameX - 30
        readonly property real cy: face.dial.cy

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        opacity: face.dial.nameShown

        // The blade: double-edged, a ridge down its middle, tapering
        // straight to the point.
        ShapePath {
            strokeColor: "#0b0a0a"
            strokeWidth: 1
            joinStyle: ShapePath.MiterJoin
            fillGradient: LinearGradient {
                x1: 0
                y1: knife.cy - 8
                x2: 0
                y2: knife.cy + 8
                GradientStop { position: 0; color: "#8d8a8c" }
                GradientStop { position: 0.46; color: "#d7d3cf" }
                GradientStop { position: 0.54; color: "#58555a" }
                GradientStop { position: 1; color: "#a9a5a6" }
            }
            startX: knife.x0
            startY: knife.cy - 8
            PathLine { x: knife.x1; y: knife.cy }
            PathLine { x: knife.x0; y: knife.cy + 8 }
            PathLine { x: knife.x0; y: knife.cy - 8 }
        }

        // Witchfire along its edges.
        ShapePath {
            fillColor: "transparent"
            strokeColor: Colors.withAlpha(face.fire, 0.75)
            strokeWidth: 1.2
            startX: knife.x0 + 14
            startY: knife.cy - 7.4
            PathLine { x: knife.x1 - 2; y: knife.cy - 0.2 }
            PathMove { x: knife.x0 + 14; y: knife.cy + 7.4 }
            PathLine { x: knife.x1 - 2; y: knife.cy + 0.2 }
        }
    }

    // The guard, black iron tipped with bone, at the circle's edge.
    Rectangle {
        x: face.dial.cx + face.r - 2
        y: face.dial.cy - height / 2
        width: 8
        height: 40
        radius: 2
        opacity: face.dial.nameShown
        border.width: 1
        border.color: "#050405"
        gradient: Gradient {
            GradientStop { position: 0; color: face.bone }
            GradientStop { position: 0.14; color: "#2b2427" }
            GradientStop { position: 0.86; color: "#1a1517" }
            GradientStop { position: 1; color: face.bone }
        }
    }
}
