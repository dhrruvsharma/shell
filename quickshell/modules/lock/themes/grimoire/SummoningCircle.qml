pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.components

// The circle of the "Summoning" lock, chalked in bone, seen from above: a
// double ring with the seven planets' names written round between its
// lines, briar grown round its outside, the heptagram inside it with a
// flame at each point, and an engraved skull at its middle. The passcode
// works it: `lit` flames (0..7) catch in the order of the star's lines,
// starting from the planet of the day, then `lines` (0..7) of the star
// burn in that order, then `names` (0..7) of the ring wake; `flare` (0..1)
// sets the whole of it ablaze, `gust` (0..1) blows its flames low and
// bloodies its chalk, and `broken` (a lockout) leaves it dark. `turn`
// (degrees) turns it, but not the skull.
Item {
    id: circle

    property real lit: 0
    property real lines: 0
    property real names: 0
    property real flare: 0
    property real gust: 0
    property bool broken: false
    property real turn: 0
    // The planet the lighting starts from (Hex.planets index).
    property int first: 0
    property real sc: 1

    readonly property real r: width / 2
    readonly property color bone: Hex.boneLight
    readonly property color fire: Hex.witchfire
    readonly property color chalk: broken ? Hex.alpha(Hex.blood, 0.8) : Qt.tint(bone, Hex.alpha(Hex.bloodHi, gust * 0.7))
    // Where each planet's point is in the lighting order, and which point
    // comes k-th.
    function nth(k) {
        return (circle.first + 3 * k) % 7;
    }
    function rankOf(p) {
        for (let k = 0; k < 7; k++)
            if (nth(k) === p)
                return k;
        return 0;
    }
    function pointAt(p, rr) {
        const a = (-90 + p * 360 / 7) * Math.PI / 180;
        return Qt.point(circle.r + rr * Math.cos(a), circle.r + rr * Math.sin(a));
    }

    readonly property var names_: ["SATVRNVS", "IVPITER", "MARS", "SOL", "VENVS", "MERCVRIVS", "LVNA"]
    readonly property real band: r * 0.865
    readonly property real letter: r * 0.052
    // The ring's writing, each letter knowing its planet, spaced evenly
    // round; each name centred on its planet's point.
    readonly property var writing: {
        const out = [];
        const step = (circle.letter * 0.86) / circle.band * 180 / Math.PI;
        for (let p = 0; p < 7; p++) {
            const word = [{ t: Hex.planets[p].glyph, sign: true }];
            for (const ch of circle.names_[p])
                word.push({ t: ch, sign: false });
            const mid = p * 360 / 7;
            for (let i = 0; i < word.length; i++)
                out.push({ t: word[i].t, sign: word[i].sign, planet: p, deg: mid + (i - (word.length - 1) / 2) * step * (word[i].sign ? 1.25 : 1) });
        }
        return out;
    }

    // A faint pool of dark under it, so it reads on any wallpaper.
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: circle.r
                centerY: circle.r
                centerRadius: circle.r * 1.05
                focalX: circle.r
                focalY: circle.r
                GradientStop { position: 0; color: Hex.alpha("#000000", 0.55) }
                GradientStop { position: 0.85; color: Hex.alpha("#000000", 0.35) }
                GradientStop { position: 1; color: Hex.alpha("#000000", 0) }
            }
            PathAngleArc { centerX: circle.r; centerY: circle.r; radiusX: circle.r * 1.05; radiusY: circle.r * 1.05; startAngle: 0; sweepAngle: 360 }
        }
    }

    // The witchfire's light on the floor, as the circle wakes.
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        opacity: Math.min(1, circle.lit / 7 * 0.6 + circle.lines / 7 * 0.25 + circle.flare * 0.8) * (1 - circle.gust * 0.7)

        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: circle.r
                centerY: circle.r
                centerRadius: circle.r
                focalX: circle.r
                focalY: circle.r
                GradientStop { position: 0; color: Hex.alpha(circle.fire, 0.22) }
                GradientStop { position: 0.7; color: Hex.alpha(circle.fire, 0.1) }
                GradientStop { position: 1; color: Hex.alpha(circle.fire, 0) }
            }
            PathAngleArc { centerX: circle.r; centerY: circle.r; radiusX: circle.r; radiusY: circle.r; startAngle: 0; sweepAngle: 360 }
        }
    }

    Item {
        id: wheel
        anchors.fill: parent
        rotation: circle.turn

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: "transparent"
                fillColor: Hex.alpha(circle.chalk, 0.45)
                PathSvg { path: ThemeShapes.thornRing(circle.r, circle.r, circle.r * 0.93, 44, circle.r * 0.032, 5, 1, 0) }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: circle.flare > 0 ? Qt.tint(Hex.alpha(circle.chalk, 0.85), Hex.alpha(circle.fire, circle.flare)) : Hex.alpha(circle.chalk, 0.85)
                strokeWidth: Math.max(1.5, 2.4 * circle.sc)
                PathAngleArc { centerX: circle.r; centerY: circle.r; radiusX: circle.r * 0.93; radiusY: circle.r * 0.93; startAngle: 0; sweepAngle: 360 }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: Hex.alpha(circle.chalk, 0.7)
                strokeWidth: Math.max(1, 1.6 * circle.sc)
                PathAngleArc { centerX: circle.r; centerY: circle.r; radiusX: circle.r * 0.8; radiusY: circle.r * 0.8; startAngle: 0; sweepAngle: 360 }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: Hex.alpha(circle.chalk, 0.3)
                strokeWidth: Math.max(1, circle.sc)
                PathAngleArc { centerX: circle.r; centerY: circle.r; radiusX: circle.r * 0.775; radiusY: circle.r * 0.775; startAngle: 0; sweepAngle: 360 }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: Hex.alpha(circle.chalk, 0.3)
                strokeWidth: Math.max(1, circle.sc)
                PathAngleArc { centerX: circle.r; centerY: circle.r; radiusX: circle.r * 0.3; radiusY: circle.r * 0.3; startAngle: 0; sweepAngle: 360 }
            }
        }

        // The star's seven lines, chalk until they burn.
        Repeater {
            model: 7

            Shape {
                id: edge
                required property int index
                readonly property point a: circle.pointAt(circle.nth(index), circle.r * 0.7)
                readonly property point b: circle.pointAt(circle.nth(index + 1), circle.r * 0.7)
                readonly property real burn: Math.max(circle.flare, Math.max(0, Math.min(1, circle.lines - index))) * (circle.broken ? 0 : 1)
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Hex.alpha(circle.fire, 0.22 * edge.burn * (1 - circle.gust))
                    strokeWidth: 7 * circle.sc
                    capStyle: ShapePath.RoundCap
                    startX: edge.a.x
                    startY: edge.a.y
                    PathLine { x: edge.a.x + (edge.b.x - edge.a.x) * edge.burn; y: edge.a.y + (edge.b.y - edge.a.y) * edge.burn }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Hex.alpha(circle.chalk, 0.5)
                    strokeWidth: Math.max(1, 1.5 * circle.sc)
                    startX: edge.a.x
                    startY: edge.a.y
                    PathLine { x: edge.b.x; y: edge.b.y }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.tint(circle.fire, Hex.alpha(Hex.flameHi, 0.3))
                    strokeWidth: Math.max(1.5, 2.4 * circle.sc)
                    capStyle: ShapePath.RoundCap
                    startX: edge.a.x
                    startY: edge.a.y
                    PathLine { x: edge.a.x + (edge.b.x - edge.a.x) * edge.burn; y: edge.a.y + (edge.b.y - edge.a.y) * Math.max(0.0001, edge.burn) }
                }
            }
        }

        // The names, a letter at a time, upright to the circle; each wakes
        // in the witchfire in its turn.
        Repeater {
            model: circle.writing

            Text {
                required property var modelData
                readonly property real wake: circle.broken ? 0 : Math.max(circle.flare, Math.max(0, Math.min(1, circle.names - circle.rankOf(modelData.planet))))
                x: circle.r + Math.cos((modelData.deg - 90) * Math.PI / 180) * circle.band - width / 2
                y: circle.r + Math.sin((modelData.deg - 90) * Math.PI / 180) * circle.band - height / 2
                rotation: modelData.deg
                text: modelData.t
                font.family: modelData.sign ? Hex.symbols : Hex.arcane
                font.pixelSize: modelData.sign ? circle.letter * 1.1 : circle.letter
                color: wake > 0 ? Qt.tint(Hex.alpha(circle.chalk, 0.6), Hex.alpha(circle.fire, wake)) : Hex.alpha(circle.chalk, modelData.sign ? 0.75 : 0.55)
            }
        }

        // A flame at each point of the star, lit in its turn.
        Repeater {
            model: 7

            Item {
                id: point
                required property int index
                readonly property point at: circle.pointAt(index, circle.r * 0.7)
                readonly property real s: circle.r * 0.062
                readonly property real on: circle.broken ? 0 : Math.max(circle.flare, Math.max(0, Math.min(1, circle.lit - circle.rankOf(index))))
                // Low and dim in a gust.
                readonly property real height_: (0.55 + 0.45 * on) * (1 - circle.gust * 0.65) * (1 + circle.flare * 0.35)
                x: at.x - width / 2
                y: at.y - height / 2
                width: s * 4
                height: s * 4
                rotation: index * 360 / 7

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    // Its light on the chalk.
                    ShapePath {
                        strokeColor: "transparent"
                        fillGradient: RadialGradient {
                            centerX: point.width / 2
                            centerY: point.height / 2
                            centerRadius: point.s * 1.9
                            focalX: point.width / 2
                            focalY: point.height / 2
                            GradientStop { position: 0; color: Hex.alpha(circle.fire, 0.5 * point.on) }
                            GradientStop { position: 1; color: Hex.alpha(circle.fire, 0) }
                        }
                        PathAngleArc { centerX: point.width / 2; centerY: point.height / 2; radiusX: point.s * 1.9; radiusY: point.s * 1.9; startAngle: 0; sweepAngle: 360 }
                    }

                    // The stub of a black candle, seen from above.
                    ShapePath {
                        strokeColor: Hex.alpha(circle.chalk, 0.7)
                        strokeWidth: Math.max(1, circle.sc)
                        fillColor: Hex.wax
                        PathAngleArc { centerX: point.width / 2; centerY: point.height / 2; radiusX: point.s * 0.5; radiusY: point.s * 0.5; startAngle: 0; sweepAngle: 360 }
                    }

                    // The flame: a drop pointing out from the middle.
                    ShapePath {
                        strokeColor: "transparent"
                        fillGradient: LinearGradient {
                            x1: 0
                            y1: point.height / 2
                            x2: 0
                            y2: point.height / 2 - point.s * 1.3 * point.height_
                            GradientStop { position: 0; color: Hex.alpha(Hex.flameHi, point.on) }
                            GradientStop { position: 1; color: Hex.alpha(circle.fire, point.on) }
                        }
                        startX: point.width / 2
                        startY: point.height / 2 - point.s * 1.35 * point.height_
                        PathQuad { x: point.width / 2 + point.s * 0.3; y: point.height / 2 + point.s * 0.05; controlX: point.width / 2 + point.s * 0.34; controlY: point.height / 2 - point.s * 0.5 * point.height_ }
                        PathArc { x: point.width / 2 - point.s * 0.3; y: point.height / 2 + point.s * 0.05; radiusX: point.s * 0.3; radiusY: point.s * 0.3; direction: PathArc.Clockwise }
                        PathQuad { x: point.width / 2; y: point.height / 2 - point.s * 1.35 * point.height_; controlX: point.width / 2 - point.s * 0.34; controlY: point.height / 2 - point.s * 0.5 * point.height_ }
                    }
                }
            }
        }
    }

    // The skull at the middle, upright whatever the circle does; its eyes
    // kindle as the circle wakes.
    Skull {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -circle.r * 0.02
        width: circle.r * 0.4
        height: circle.r * 0.48
        hatch: Math.max(2.2, 3.2 * circle.sc)
        worn: 0.5
        glow: circle.broken ? 0 : Math.min(1, circle.lit / 7 * 0.45 + circle.lines / 7 * 0.25 + circle.names / 7 * 0.3 + circle.flare) * (1 - circle.gust * 0.8)
    }
}
