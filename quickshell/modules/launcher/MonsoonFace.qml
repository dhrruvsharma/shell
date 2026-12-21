pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.colors
import "MonsoonPalm.js" as Palm

// Monsoon palm dial (Omarchy test branch).
// The glass and a rain-washed palmy landscape roll onto the display with
// the wheel, but the botanical scene stays upright as the apps turn.
Item {
    id: face

    required property LauncherDial dial
    readonly property real r: dial.radius

    function moss(base, amount, alpha) {
        return Qt.rgba(base.r * (1 - amount) + 0.093 * amount,
                       base.g * (1 - amount) + 0.20 * amount,
                       base.b * (1 - amount) + 0.147 * amount, alpha);
    }

    Item {
        id: disc
        x: face.dial.cx - face.r
        y: face.dial.cy - face.r
        width: face.r * 2
        height: width

        // Glass plate, with the theme's tones kept beneath a forest tint.
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            border.width: 1
            border.color: Colors.withAlpha(face.dial.accent, 0.42)
            gradient: Gradient {
                GradientStop { position: 0; color: face.moss(Colors.surface_container_high, 0.32, 0.88) }
                GradientStop { position: 0.24; color: face.moss(Colors.surface_container, 0.43, 0.87) }
                GradientStop { position: 0.76; color: face.moss(Colors.surface_container_low, 0.45, 0.91) }
                GradientStop { position: 1; color: face.moss(Colors.surface_container_high, 0.30, 0.88) }
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: (face.r - 34) * 2
            height: width
            radius: width / 2
            border.width: 1
            border.color: Colors.withAlpha(face.dial.accent, 0.20)
            gradient: Gradient {
                GradientStop { position: 0; color: face.moss(Colors.surface_container_low, 0.64, 0.27) }
                GradientStop { position: 0.65; color: face.moss(Colors.surface_container_lowest, 0.48, 0.40) }
                GradientStop { position: 1; color: face.moss(Colors.surface_container, 0.60, 0.22) }
            }
        }

        // Monsoon landscape painting (Omarchy test branch).
        // A local original painting fills the exposed inner glass plate.
        // Paint only when the asset, size or fallback palette changes.
        // The existing procedural palm remains a graceful offline fallback.
        Canvas {
            id: palmCanvas
            x: face.r * 1.16
            y: face.r * 0.01
            width: face.r * 0.84
            height: face.r * 1.98
            readonly property color artworkAccent: face.dial.accent
            readonly property url paintingSource: Qt.resolvedUrl("MonsoonLandscape.png")
            readonly property real imageWidth: 887
            readonly property real imageHeight: 1774

            renderTarget: Canvas.Image
            renderStrategy: Canvas.Immediate

            onAvailableChanged: {
                if (available) {
                    if (!isImageLoaded(paintingSource) && !isImageLoading(paintingSource))
                        loadImage(paintingSource);
                    requestPaint();
                }
            }
            Component.onCompleted: {
                if (available && !isImageLoaded(paintingSource) && !isImageLoading(paintingSource))
                    loadImage(paintingSource);
            }
            onImageLoaded: requestPaint()
            onWidthChanged: if (available) requestPaint()
            onHeightChanged: if (available) requestPaint()
            onArtworkAccentChanged: if (available && !isImageLoaded(paintingSource)) requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                if (!ctx) return;
                const r = face.r, w = palmCanvas.width, h = palmCanvas.height;
                if (r <= 34 || w <= 0 || h <= 0) return;
                ctx.clearRect(0, 0, w, h);

                if (palmCanvas.isImageLoaded(palmCanvas.paintingSource)) {
                    // Clip to the same circular inner plate; use uniform
                    // cover scaling so the painted palms aren't stretched.
                    const scale = Math.max(w / palmCanvas.imageWidth, h / palmCanvas.imageHeight);
                    const dw = palmCanvas.imageWidth * scale;
                    const dh = palmCanvas.imageHeight * scale;
                    ctx.save();
                    ctx.beginPath();
                    ctx.arc(-0.16 * r, 0.99 * r, r - 35, 0, Math.PI * 2);
                    ctx.clip();
                    ctx.globalAlpha = 0.94;
                    ctx.drawImage(palmCanvas.paintingSource, (w - dw) / 2, (h - dh) / 2, dw, dh);
                    ctx.restore();
                } else {
                    // The original artwork remains available if the painting
                    // has not loaded yet or its local file is missing.
                    const c = palmCanvas.artworkAccent;
                    ctx.save();
                    ctx.translate(0.04 * r, 0.09 * r);
                    Palm.paint(ctx, 0.80 * r, 1.80 * r, r,
                        [c.r * 255, c.g * 255, c.b * 255]);
                    ctx.restore();
                }
            }
        }

        // Only the scaled minute marks turn with the app wheel. The palm,
        // plate and backwater motif stay upright while scrolling/searching.
        Item {
            anchors.fill: parent
            rotation: face.dial.turn

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: Colors.withAlpha(face.dial.accent, 0.44)
                    strokeWidth: 1
                    fillColor: "transparent"
                    PathMultiline {
                        paths: {
                            const out = [];
                            for (let i = 0; i < 120; i++) {
                                const a = i * 3 * Math.PI / 180;
                                const l = i % 10 === 0 ? 16 : 7;
                                out.push([
                                    Qt.point(face.r + Math.cos(a) * (face.r - 8), face.r + Math.sin(a) * (face.r - 8)),
                                    Qt.point(face.r + Math.cos(a) * (face.r - 8 - l), face.r + Math.sin(a) * (face.r - 8 - l))
                                ]);
                            }
                            return out;
                        }
                    }
                }
            }
        }
    }

    // The original wheel's stationary pointer, halo and leader line:
    // these stay aligned with the existing app hit-testing and name.
    Rectangle {
        x: face.dial.cx + face.dial.track - width / 2
        y: face.dial.cy - height / 2
        width: 96
        height: 96
        radius: 48
        color: Colors.withAlpha(face.dial.accent, 0.14)
        border.width: 1
        border.color: Colors.withAlpha(face.dial.accent, 0.45)
    }
    Rectangle {
        x: face.dial.cx + face.r - width - 4
        y: face.dial.cy - height / 2
        width: 34
        height: 8
        radius: 4
        color: face.dial.accent
    }
    // Monsoon coconut-leaf pointer (Omarchy test branch).
    // Replace only the leader beyond the selected app, not the pointer,
    // halo, app icons, the palm, or wheel interaction.
    Canvas {
        id: leafLeader
        x: face.dial.cx + face.dial.track + 52
        y: face.dial.cy - height / 2
        width: Math.max(0, face.dial.nameX - 24 - x)
        height: 30
        visible: width >= 4
        opacity: face.dial.nameShown
        readonly property color leafAccent: face.dial.accent

        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: if (available) requestPaint()
        onHeightChanged: if (available) requestPaint()
        onLeafAccentChanged: if (available) requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            if (!ctx) return;
            const c = leafLeader.leafAccent;
            Palm.paintLeader(ctx, leafLeader.width, leafLeader.height,
                [c.r * 255, c.g * 255, c.b * 255]);
        }
    }
}
