pragma ComponentBehavior: Bound
import QtQuick

// Monsoon Glass material (Omarchy test branch).
// A colour-only optical finish; geometry, opacity and input are owned by
// the host component. Reuse the same highlights for pills, bands and panels.
QtObject {
    id: glass

    property color base: "transparent"
    property color ink: "#ffffff"
    property bool active: false
    property real intensity: 1

    function luminance(c) {
        const lin = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
    }

    function contrast(a, b) {
        const x = luminance(a), y = luminance(b);
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
    }

    // Mix RGB only, retaining EXACTLY the host's original alpha. Adding
    // translucent overlays instead would make transparent bars more opaque.
    function mixed(amount) {
        const q = glass.base;
        const a = Math.min(1, Math.abs(amount));
        const t = amount < 0 ? 0 : 1;
        return Qt.rgba(q.r + (t - q.r) * a, q.g + (t - q.g) * a,
            q.b + (t - q.b) * a, q.a);
    }

    // Bevel highlights at the outside of a surface can be brighter. Where
    // the text lies, do not lower contrast below 4.5:1 (or the original
    // contrast if a user's own foreground was already below that target).
    function shade(amount, guardInk) {
        const original = glass.base;
        if (!glass.active || original.a <= 0)
            return original;
        let value = amount * Math.max(0, Math.min(1, glass.intensity));
        if (!guardInk)
            return mixed(value);
        const target = Math.min(4.5, contrast(original, glass.ink));
        for (let i = 0; i < 7; i++) {
            const candidate = mixed(value);
            if (contrast(candidate, glass.ink) + 0.0001 >= target)
                return candidate;
            value *= 0.5;
        }
        return original;
    }

    readonly property color rim: shade(0.46, false)
    readonly property color shoulder: shade(0.19, true)
    readonly property color body: shade(0.045, true)
    readonly property color depth: shade(-0.12, true)
    readonly property color lower: shade(0.12, true)
    readonly property color reflected: shade(0.29, false)
}
