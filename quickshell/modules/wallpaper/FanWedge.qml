import QtQuick

// One blade of the wallpaper picker's fan (the "fan" design): the wedge of
// the screen between two rays from the hub, showing its wallpaper at full
// screen size through it (shaders/fan_wedge.frag). The item covers only
// the blade's bounding box on the screen, so a thin blade costs little.
//
// Placed in an item that fills the screen: x/y are screen pixels.
ShaderEffect {
    id: wedge

    // The texture (an Image) and its width over its height.
    property var source
    property real sourceAspect: 16 / 9
    // The screen, and the hub the rays start from, in its pixels.
    property real screenW: 1
    property real screenH: 1
    property real hubX: 0
    property real hubY: 0
    // The blade's rays, the anticlockwise one first: radians from
    // leftward, positive down (clockwise), a0 < a1 < a0 + pi.
    property real a0: 0
    property real a1: 0
    // See the shader.
    property real picture: 1
    property real solid: 1
    property color fill: "black"
    property real dim: 0
    property real shade: 0.3
    property real edge0: 0
    property real edge1: 0
    property color lineColor: "white"
    property real lineWidth: 1.2

    // Where a ray from the hub leaves the screen.
    function exit(a) {
        const dx = -Math.cos(a), dy = Math.sin(a);
        let t = 1e9;
        if (dx < -1e-6)
            t = Math.min(t, hubX / -dx);
        else if (dx > 1e-6)
            t = Math.min(t, (screenW - hubX) / dx);
        if (dy < -1e-6)
            t = Math.min(t, hubY / -dy);
        else if (dy > 1e-6)
            t = Math.min(t, (screenH - hubY) / dy);
        return Qt.point(hubX + dx * t, hubY + dy * t);
    }

    // The blade's corners on the screen: the hub, where its rays leave,
    // and the screen's corners between them.
    readonly property rect box: {
        const pts = [Qt.point(hubX, hubY), exit(a0), exit(a1)];
        const am = (a0 + a1) / 2;
        for (const c of [Qt.point(0, 0), Qt.point(screenW, 0), Qt.point(0, screenH), Qt.point(screenW, screenH)]) {
            // The corner's angle round the hub, from the blade's middle.
            let psi = Math.atan2(c.y - hubY, hubX - c.x) - am;
            psi = Math.atan2(Math.sin(psi), Math.cos(psi));
            if (psi > a0 - am && psi < a1 - am)
                pts.push(c);
        }
        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
        for (const p of pts) {
            x0 = Math.min(x0, p.x);
            y0 = Math.min(y0, p.y);
            x1 = Math.max(x1, p.x);
            y1 = Math.max(y1, p.y);
        }
        // A margin for the soft edges and the lines.
        const m = 3;
        x0 = Math.max(0, Math.floor(x0 - m));
        y0 = Math.max(0, Math.floor(y0 - m));
        x1 = Math.min(screenW, Math.ceil(x1 + m));
        y1 = Math.min(screenH, Math.ceil(y1 + m));
        return Qt.rect(x0, y0, Math.max(1, x1 - x0), Math.max(1, y1 - y0));
    }

    readonly property real screenAspect: screenW / Math.max(1, screenH)
    readonly property vector4d crop: screenAspect > sourceAspect
        ? Qt.vector4d(0, (1 - sourceAspect / screenAspect) / 2, 1, sourceAspect / screenAspect)
        : Qt.vector4d((1 - screenAspect / sourceAspect) / 2, 0, screenAspect / sourceAspect, 1)
    readonly property vector2d pixels: Qt.vector2d(width, height)
    readonly property vector2d offset: Qt.vector2d(x, y)
    readonly property vector2d screen: Qt.vector2d(screenW, screenH)
    readonly property vector2d hub: Qt.vector2d(hubX - x, hubY - y)

    x: box.x
    y: box.y
    width: box.width
    height: box.height
    blending: true
    fragmentShader: Qt.resolvedUrl("../../shaders/fan_wedge.frag.qsb")
}
