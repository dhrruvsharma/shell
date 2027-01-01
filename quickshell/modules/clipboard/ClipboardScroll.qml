pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell.Io
import qs.colors
import qs.components
import qs.services as Services
import qs.modules.customizer

// The clipboard as a hanging scroll: a pin at the pointer, a cord over it to
// a rod, and the sheet let down from there, what's left of it still wound on
// the roll at its foot. The roll is thick with what's further down, and
// turns as it's scrolled through. Its sections run on from one another, each
// with its ribbon at the head: the history, emoji, kaomoji and GIFs.
//
// It's hung with hang(), once the pointer's place is known, and rolls itself
// up again with close(): `closing` as that starts, `gone` when it's done.
// Until then it's drawn whole, out of sight: its shaders are made ready for
// each window it's in, which would hold up the first frames of its opening.
Item {
    id: root

    required property ClipHistory history
    property int section: 0
    // An entry's being dragged out: out of its way until it's dropped.
    property bool dragging: false

    signal closing
    signal gone

    // ── Its make ─────────────────────────────────────────────────────────────
    readonly property real margin: 10       // kept from the screen's edges
    readonly property real pad: 48          // round it, for its shadow and swing
    readonly property real rodW: 444
    readonly property real sheetW: 392
    readonly property real inset: (root.rodW - root.sheetW) / 2
    readonly property real cordH: 28
    readonly property real rodR: 7
    readonly property real rollMin: 9.5
    readonly property real rollMax: 17
    readonly property real bandH: 60
    readonly property real viewMax: Math.max(160, Math.min(428, root.height - 2 * root.margin - root.above - root.bandH - 2 * root.rollMax - 6))
    // Cord and rod.
    readonly property real above: root.cordH + 2 * root.rodR

    // ── Hanging ──────────────────────────────────────────────────────────────
    property string phase: "warming"        // warming | opening | open | closing
    property int drawn: 0                   // frames, while it's warming
    property real fromX: 0
    property real fromY: 0
    property real pinX: 0
    property real pinTo: 0
    property real pinY: root.pinTo

    // How far the cord's fallen, the rods have come out to their width, and
    // the sheet's been let down (which may be a little too far).
    property real fallen: 1
    property real spread: 1
    property real paid: 1
    property real shown: 0.01

    readonly property Item page: pages.count > root.section ? pages.itemAt(root.section)?.item ?? null : null

    // How much of the section is on show.
    readonly property real wantView: !root.page ? 160 : root.page.blank ? 168 : Math.max(44, Math.min(root.viewMax, root.page.contentHeight + 2 * root.lead))
    readonly property real lead: 8          // above the first entry, below the last
    property real view: root.wantView
    Behavior on view {
        enabled: root.phase === "open"
        NumberAnimation {
            duration: 300
            easing.type: Easing.OutCubic
        }
    }
    readonly property real sheetL: Math.max(0, (root.bandH + root.view) * root.paid)
    readonly property real wound: (root.page?.rest ?? 0) + Math.max(0, root.bandH + root.view - root.sheetL)
    readonly property real rollR: Math.min(root.rollMax, Math.sqrt(root.rollMin * root.rollMin + 0.0118 * root.wound))

    function hang(x, y) {
        if (root.phase !== "warming")
            return;
        const reach = root.above + root.bandH + root.wantView + 2 * root.rollMax;
        root.fromX = x;
        root.pinX = Math.max(root.rodW / 2 + root.margin, Math.min(root.width - root.rodW / 2 - root.margin, x));
        if (y + reach <= root.height - root.margin) {
            root.fromY = root.pinTo = y;
        } else {
            // No room below: it's drawn up out of the roll instead, which
            // stays at the pointer.
            root.fromY = y - root.above - root.rollR;
            root.pinTo = Math.max(root.margin, Math.min(root.height - root.margin - reach, y - reach + root.rollMax));
        }
        root.fallen = root.spread = root.paid = root.shown = 0;
        root.phase = "opening";
        opening.start();
    }

    Component.onCompleted: slip.focusInput()

    Connections {
        target: root.Window.window
        enabled: root.phase === "warming" && root.drawn < 2
        function onFrameSwapped() {
            root.drawn++;
        }
    }

    // Hoisted when a longer section would go off the foot of the screen.
    readonly property real tooLow: root.pinTo + root.above + root.bandH + root.wantView + 2 * root.rollMax - (root.height - root.margin)
    onTooLowChanged: if (root.phase === "open" && root.tooLow > 0.5)
        root.pinTo -= root.tooLow
    Behavior on pinY {
        enabled: root.phase === "open"
        NumberAnimation {
            duration: 300
            easing.type: Easing.OutCubic
        }
    }

    function close() {
        if (root.phase === "closing")
            return;
        if (root.phase === "warming") {
            root.vanish();
            return;
        }
        root.phase = "closing";
        opening.stop();
        root.closing();
        furling.start();
    }

    // An entry's chosen: it's copied at once, sealed, and the scroll goes.
    function take(item, copy) {
        if (root.phase === "closing" || !item)
            return;
        root.phase = "closing";
        opening.stop();
        copy();
        const at = item.mapToItem(body, item.width, item.height / 2);
        seal.x = Math.min(at.x - 8, root.pad + root.inset + root.sheetW - 30) - seal.width;
        seal.y = Math.max(root.pad + root.above + root.bandH + 4, Math.min(foot.y - seal.height + 4, at.y - seal.height / 2));
        seal.stamp();
        root.closing();
        sealed.start();
    }

    Timer {
        id: sealed
        interval: 330
        onTriggered: furling.start()
    }

    // What was dragged out was let go. Dropped on a window, that's the scroll
    // done with, as after a copy; over nothing, it comes back. Whether it was
    // taken doesn't reach here (Qt's always told "ignored", by Hyprland, and
    // says so on niri whatever it's told), so it's whether the pointer is over
    // a window, or on niri and Umbriel, which won't say where that is, if
    // there's one up.
    function letGo(action) {
        if (action !== Qt.IgnoreAction)
            root.vanish();
        else if (Services.Compositor.isHyprland)
            landing.running = true;
        else if (Services.Compositor.backend.windowsShownOn(Screen.name).length > 0)
            root.vanish();
        else
            root.dragging = false;
    }

    Process {
        id: landing
        command: ["sh", "-c", "hyprctl -j cursorpos; echo ,; hyprctl -j clients"]
        stdout: StdioCollector {
            id: landed
        }
        onExited: {
            let taken = false;
            try {
                const [at, windows] = JSON.parse("[" + landed.text + "]");
                taken = windows.some(w => w.visible && at.x >= w.at[0] && at.x < w.at[0] + w.size[0] && at.y >= w.at[1] && at.y < w.at[1] + w.size[1]);
            } catch (e) {
            }
            if (taken)
                root.vanish();
            else
                root.dragging = false;
        }
    }

    // Gone without being rolled up: it's out of sight already.
    function vanish() {
        root.phase = "closing";
        root.closing();
        root.gone();
    }

    // The ink comes up as the sheet's let down past it, less slowly towards
    // the end, so that none of it's still to come then. `y` is in the view.
    readonly property real drying: 6 + 90 * Math.min(1, 3 * Math.max(0, 1 - root.paid))
    function inkAt(y) {
        if (root.phase === "open")
            return 1;
        return Math.max(0, Math.min(1, (root.sheetL - root.bandH - y) / root.drying));
    }

    // Whether the pointer has really moved to `mouse` in `area`, rather than
    // the entries under it: it's over one as the scroll opens, and as it's
    // scrolled.
    property point lastPointer: Qt.point(-1, -1)
    function pointerMoved(area, mouse) {
        const p = area.mapToItem(null, mouse.x, mouse.y);
        const far = Math.abs(p.x - root.lastPointer.x) + Math.abs(p.y - root.lastPointer.y);
        const first = root.lastPointer.x < 0;
        if (!first && far < 2)
            return false;
        root.lastPointer = p;
        return !first;
    }

    SequentialAnimation {
        id: opening

        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "shown"
                from: 0
                to: 1
                duration: 90
            }
            NumberAnimation {
                target: root
                property: "spread"
                from: 0.12
                to: 1
                duration: 250
                easing.type: Easing.OutBack
                easing.overshoot: 0.9
            }
            NumberAnimation {
                target: root
                property: "fallen"
                from: 0
                to: 1
                duration: 260
                easing.type: Easing.OutBack
                easing.overshoot: 1.5
            }
            SequentialAnimation {
                PauseAnimation {
                    duration: 100
                }
                ScriptAction {
                    script: swing.begin(root.pinX < root.fromX - 1 ? -1 : 1)
                }
                NumberAnimation {
                    target: root
                    property: "paid"
                    from: 0
                    to: 1
                    duration: 600
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.2, 0.55, 0.24, 1.055, 1, 1]
                }
            }
        }
        ScriptAction {
            script: root.phase = "open"
        }
    }

    SequentialAnimation {
        id: furling

        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "paid"
                to: 0
                duration: 230
                easing.type: Easing.InOutQuad
            }
            SequentialAnimation {
                PauseAnimation {
                    duration: 150
                }
                ParallelAnimation {
                    NumberAnimation {
                        target: root
                        property: "spread"
                        to: 0.1
                        duration: 150
                        easing.type: Easing.InQuad
                    }
                    NumberAnimation {
                        target: root
                        property: "fallen"
                        to: 0
                        duration: 150
                        easing.type: Easing.InQuad
                    }
                    NumberAnimation {
                        target: root
                        property: "shown"
                        to: 0
                        duration: 150
                        easing.type: Easing.InQuad
                    }
                }
            }
        }
        ScriptAction {
            script: root.gone()
        }
    }

    // ── Sections ─────────────────────────────────────────────────────────────
    // The next one's further along the same sheet: it comes up off the roll
    // as this one goes, or back down from under the head.
    property int leaving: -1
    property real way: 1
    property real slide: 0          // the new one's distance from its place
    property real base: 0           // paper gone by before the section's top
    readonly property real far: root.viewMax + 40

    function goTo(i) {
        if (i === root.section || i < 0 || i >= pages.count || root.phase === "closing")
            return;
        sliding.stop();
        root.leaving = root.section;
        root.way = i > root.section ? 1 : -1;
        root.base += (root.page?.gone ?? 0) + root.way * root.far;
        root.slide = root.way * root.far;
        slip.text = "";
        root.section = i;
        slip.focusInput();
        sliding.start();
    }

    SequentialAnimation {
        id: sliding

        NumberAnimation {
            target: root
            property: "slide"
            to: 0
            duration: 420
            easing.type: Easing.OutCubic
        }
        ScriptAction {
            script: root.leaving = -1
        }
    }

    readonly property real run: root.base - root.slide + (root.page?.gone ?? 0)

    function keyed(event) {
        const p = root.page;
        const ctrl = event.modifiers & Qt.ControlModifier;
        event.accepted = true;
        switch (event.key) {
        case Qt.Key_Escape:
            if (!p?.back?.())
                root.close();
            return;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            p?.take();
            return;
        case Qt.Key_Down:
            root.browsing = true;
            p?.step(0, 1);
            return;
        case Qt.Key_Up:
            root.browsing = true;
            p?.step(0, -1);
            return;
        case Qt.Key_PageDown:
            p?.step(0, root.page?.leap ?? 7);
            return;
        case Qt.Key_PageUp:
            p?.step(0, -(root.page?.leap ?? 7));
            return;
        case Qt.Key_Tab:
            root.goTo((root.section + 1) % pages.count);
            return;
        case Qt.Key_Backtab:
            root.goTo((root.section + pages.count - 1) % pages.count);
            return;
        case Qt.Key_Left:
        case Qt.Key_Right:
            // Among the emoji and GIFs they go sideways, once you're down there (or
            // have nothing written to move through).
            if (p?.sideways && !ctrl && (root.browsing || slip.text === "")) {
                root.browsing = true;
                p?.step(event.key === Qt.Key_Left ? -1 : 1, 0);
                return;
            }
            break;
        }
        event.accepted = false;
    }
    property bool browsing: false

    function clearSearch() {
        slip.text = "";
    }

    // ── The scroll ───────────────────────────────────────────────────────────
    // Hung in a frame of a fixed size, so that the picture taken of it while
    // it swings needn't be made anew as it lengthens.
    Item {
        id: body

        x: root.phase === "warming" ? -4000 : Math.round(root.fromX + (root.pinX - root.fromX) * Math.min(1, root.spread) - root.rodW / 2 - root.pad)
        y: root.phase === "open" ? Math.round(root.pinY - root.pad) : root.fromY + (root.pinY - root.fromY) * Math.min(1, root.paid) - root.pad
        width: root.rodW + 2 * root.pad
        height: 2 * root.pad + root.above + root.bandH + root.viewMax + 2 * root.rollMax + 14
        opacity: root.dragging ? 0 : root.shown

        Behavior on opacity {
            enabled: root.phase === "open"
            NumberAnimation {
                duration: 140
                easing.type: Easing.OutCubic
            }
        }

        transform: Scale {
            origin.x: body.width / 2
            origin.y: root.pad
            xScale: root.spread
            yScale: 0.55 + 0.45 * Math.min(1, root.spread)
        }

        // Through a picture of it while it swings, and from the start of its
        // opening (that's one change fewer on the way).
        layer.enabled: swing.running || root.phase === "opening" || root.phase === "warming" && root.drawn === 0
        layer.smooth: true
        layer.effect: ShaderEffect {
            property real pinX: body.width / 2
            property real pinY: root.pad
            property real headAngle: swing.head
            property real footAngle: swing.trail
            property real hangs: root.above + root.sheetL
            mesh: GridMesh {
                resolution: Qt.size(1, 32)
            }
            vertexShader: Qt.resolvedUrl("../../shaders/scroll_sway.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../shaders/scroll_sway.frag.qsb")
        }

        // Where the rod is, and the foot's roll.
        readonly property real rodY: root.pad + root.cordH * root.fallen + root.rodR
        readonly property real rollY: body.rodY + root.rodR + root.sheetL + root.rollR

        // Its shadow on whatever's behind.
        RectangularShadow {
            x: root.pad + root.inset
            y: body.rodY
            width: root.sheetW
            height: body.rollY - body.rodY + root.rollR
            offset.y: 12
            blur: 34
            radius: 6
            color: Colors.withAlpha("#000000", 0.5)
        }
        RectangularShadow {
            x: root.pad + 6
            y: body.rollY - root.rollR
            width: root.rodW - 12
            height: 2 * root.rollR
            offset.y: 6
            blur: 16
            radius: root.rollR
            color: Colors.withAlpha("#000000", 0.42)
        }

        // Clicks on the scroll itself stay on it.
        MouseArea {
            x: root.pad
            y: body.rodY - root.rodR
            width: root.rodW
            height: body.rollY + root.rollR - y
            acceptedButtons: Qt.AllButtons
            onPressed: slip.focusInput()
        }

        ScrollTiles {
            id: tiles
        }

        ScrollShader {
            tiles: tiles
            x: root.pad + root.inset
            y: body.rodY
            width: root.sheetW
            height: body.rollY - body.rodY
            band: root.rodR + root.bandH
            run: root.run
        }

        // What's written on it, between the cloth (or the holes) down either
        // side, with room beside it for the bead.
        Item {
            id: opened
            readonly property real edge: ScrollStyle.make.mount + (ScrollStyle.make.holes ? 23 : 0)
            x: root.pad + root.inset + opened.edge
            y: body.rodY + root.rodR + root.bandH
            width: root.sheetW - 2 * opened.edge
            height: Math.max(0, root.sheetL - root.bandH)
            clip: true

            Repeater {
                id: pages
                model: [clips, emoji, kaomoji, gifs]

                Loader {
                    id: slot
                    required property int index
                    required property var modelData
                    readonly property bool here: slot.index === root.section
                    active: slot.here || slot.index === root.leaving
                    enabled: slot.here
                    x: 10
                    y: root.lead + (slot.here ? root.slide : root.slide - root.way * root.far)
                    width: opened.width - 20
                    // Its full height from the start: the sheet's let down
                    // past it.
                    height: (root.phase === "open" ? root.view : root.wantView) - 2 * root.lead
                    sourceComponent: slot.modelData
                }
            }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: (root.view - height) / 2 + root.slide
                spacing: 8
                opacity: root.page?.blank ? 1 : 0
                visible: opacity > 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: 160
                    }
                }

                MaterialIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.page?.blankGlyph ?? ""
                    font.pixelSize: 30
                    color: BookStyle.inkFaint
                    opacity: 0.7
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.page?.blankText ?? ""
                    textFormat: Text.PlainText
                    font.family: BookStyle.display
                    font.pixelSize: BookStyle.bodySize + 3
                    color: BookStyle.inkSoft
                }
            }
        }

        Component {
            id: clips
            ClipPage {
                history: root.history
                scroll: root
                query: slip.text
            }
        }
        Component {
            id: emoji
            EmojiPage {
                scroll: root
                query: slip.text
            }
        }
        Component {
            id: kaomoji
            KaoPage {
                scroll: root
                query: slip.text
            }
        }
        Component {
            id: gifs
            GifPage {
                scroll: root
                query: slip.text
            }
        }

        Seal {
            id: seal
        }

        // The head, as far as it's been let down.
        Item {
            id: head
            x: root.pad + root.inset
            y: body.rodY
            width: root.sheetW
            height: root.rodR + Math.min(root.sheetL, root.bandH + 24)
            clip: true

            SearchSlip {
                id: slip
                x: 14
                y: root.rodR + 13
                width: ribbons.x - x - 14
                hint: root.section === 0 ? ScrollStyle.word("search") : root.section === 1 ? "Search emoji" : root.section === 2 ? "Search kaomoji" : root.page?.hint ?? ""
                readonly property int clips: root.history.entries.length
                wipes: root.section === 0 ? slip.clips > 0 : root.page?.forgets ?? false
                wipeWord: root.section !== 0 ? "Forget key?" : slip.clips === 1 ? "Wipe it?" : "Wipe all " + slip.clips + "?"
                offersKey: root.page?.offersKey ?? false
                secret: root.page?.keying ?? false
                onTextChanged: root.browsing = false
                onPressed: event => root.keyed(event)
                onWiped: {
                    if (root.section === 0)
                        root.history.wipe();
                    else
                        root.page?.forget?.();
                }
                onKeyAsked: root.page?.askKey?.()
            }

            Row {
                id: ribbons
                x: parent.width - width - 16
                spacing: 5

                Repeater {
                    model: [{ glyph: "󰅍" }, { glyph: "󰞅" }, { mark: "ツ" }, { glyph: "󰵸" }]

                    Ribbon {
                        required property var modelData
                        required property int index
                        glyph: modelData.glyph ?? ""
                        mark: modelData.mark ?? ""
                        on: root.section === index
                        onClicked: root.goTo(index)
                    }
                }
            }
        }

        // The roll, and the label round it.
        ScrollShader {
            id: foot
            tiles: tiles
            part: 1
            x: root.pad
            y: body.rollY - height / 2
            width: root.rodW
            height: 2 * root.rollMax + 14
            run: root.run + root.sheetL
            bodyR: root.rollR
            bodyInset: root.inset
        }

        ScrollLabel {
            anchors.horizontalCenter: foot.horizontalCenter
            y: body.rollY - height / 2
            rollR: root.rollR
            count: root.page ? root.page.amount + " " + root.page.noun : ""
            text: root.page?.about || (root.page?.blank ? "esc close" : "↵ copy  ·  esc close")
            opacity: Math.max(0, Math.min(1, root.spread * 4 - 3))
        }

        ScrollShader {
            tiles: tiles
            part: 1
            x: root.pad
            y: body.rodY - height / 2
            width: root.rodW
            height: 40
            coreR: root.rodR
        }

        Cord {
            x: body.width / 2 - reach
            y: root.pad
            fall: Math.max(0.5, root.cordH * root.fallen)
        }
    }

    // How it swings after it's let go: less and less, the foot after the
    // head.
    FrameAnimation {
        id: swing

        property real t: 0
        property real force: 0.02
        readonly property real head: swing.at(swing.t)
        readonly property real trail: 1.7 * swing.at(swing.t - 0.1)

        function at(t) {
            return t <= 0 ? 0 : swing.force * Math.exp(-t / 0.32) * Math.sin(t * 6.6);
        }

        function begin(way) {
            swing.t = 0;
            swing.force = 0.021 * way;
            swing.start();
        }

        onTriggered: {
            swing.t += Math.min(0.05, swing.frameTime);
            if (swing.t > 1.7)
                swing.stop();
        }
    }
}
