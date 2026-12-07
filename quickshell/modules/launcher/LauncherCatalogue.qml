pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.colors
import qs.modules.control
import qs.services as Services

// The launcher as a library's card catalogue: a cabinet of small drawers
// slides in from the left edge, one drawer to a letter, with a first drawer
// of the most borrowed apps when there are any. The open drawer stands
// pulled out beside it, its cards (CatalogueCard) on end, the front one
// read in full and the tops and tabs of the ones behind showing.
//
// ↑↓ (or the scroll wheel) flip through the cards, ←→ and Tab go from
// drawer to drawer. Typing looks it up: the drawer of the first letter
// comes out with the cards that match (AppRegistry.search), best first;
// a card filed under another heading than its name is a "see" card. Enter
// (or a click on the front card) borrows the app: stamped, and launched.
LauncherStage {
    id: root

    hints: "type to look it up    ↑ ↓  flip    ← →  drawers    ↵  borrow    ⇧⇥  see also    esc  close"
    keyHandler: event => root.navKey(event)
    // Typing fast re-files the drawer once, when it pauses.
    debounce: 150
    wheelHandler: wheel => root.flipBy(wheel.angleDelta.y > 0 ? -1 : 1)

    // Cards on newsprint's paper are paper; elsewhere they're the theme's
    // own surface.
    readonly property bool paperCards: ControlStyle.paper

    // ── The drawers ──────────────────────────────────────────────────────────

    function letterOf(s) {
        const c = String(s ?? "").trim().charAt(0).toUpperCase();
        return c >= "A" && c <= "Z" ? c : "#";
    }

    // [{ id, label, title, apps }]: the most borrowed first, then A to Z,
    // then everything else.
    readonly property var drawers: {
        const list = [];
        const apps = Services.AppRegistry.apps;
        const reg = Services.AppRegistry;
        const used = apps.filter(a => reg.launchCount(a) > 0).sort((a, b) => reg.usageWeight(b) - reg.usageWeight(a)).slice(0, 24);
        if (used.length > 0)
            list.push({
                id: "★",
                label: "★",
                title: "Most borrowed",
                apps: used
            });
        const by = {};
        for (const a of apps) {
            const l = letterOf(a.name);
            if (!by[l])
                by[l] = [];
            by[l].push(a);
        }
        const letters = Object.keys(by).sort((a, b) => a === "#" ? 1 : b === "#" ? -1 : a.localeCompare(b));
        for (const l of letters)
            list.push({
                id: l,
                label: l,
                title: l === "#" ? "Others" : l,
                apps: by[l]
            });
        return list;
    }

    property int drawerIndex: 0
    // Something's typed (shown at once on the drawer's label), and the
    // search the cards are filed by (once typing pauses).
    readonly property bool typing: query.trim().length > 0
    readonly property bool searching: settledQuery.trim().length > 0
    // The drawer pulled out: the one being browsed, or the search's letter.
    readonly property int openDrawer: searching ? drawers.findIndex(d => d.id === letterOf(settledQuery)) : drawerIndex
    // The cards in it: replaced only when they're different cards, so a
    // search that finds the same ones leaves them standing.
    property var cards: []
    readonly property int count: cards.length

    function refreshCards() {
        const q = settledQuery.trim();
        const next = q.length > 0 ? Services.AppRegistry.search(q).slice(0, 60) : drawerIndex < drawers.length ? drawers[drawerIndex].apps : [];
        if (next.length === cards.length && next.every((a, i) => a.id === cards[i].id))
            return;
        cards = next;
    }

    onSettledQueryChanged: refreshCards()
    onDrawerIndexChanged: refreshCards()
    onDrawersChanged: refreshCards()

    // A card the search found under another heading than its name.
    function isCross(app) {
        if (!searching)
            return false;
        const first = settledQuery.trim().toLowerCase().split(/\s+/)[0];
        return !app.name.toLowerCase().split(/[\s\-_.]+/).some(w => w.startsWith(first)) && !app.name.toLowerCase().startsWith(first);
    }

    // ── Flipping ─────────────────────────────────────────────────────────────

    // Where the cards stand, in cards from the first: `position` as they
    // flip, `target` where they're going (whole when at rest).
    property real position: 0
    property real target: 0
    readonly property int current: count > 0 ? Math.max(0, Math.min(count - 1, Math.round(target))) : -1
    readonly property var app: current >= 0 ? cards[current] : null
    property int actionIndex: -1
    onCurrentChanged: actionIndex = -1

    // New cards in the drawer: they settle in from the back.
    // (Unless the same card leads them: then they just come to it.)
    property string _leadId: ""
    onCardsChanged: {
        const lead = cards.length > 0 ? cards[0].id : "";
        flipping.stop();
        target = 0;
        if (lead !== _leadId)
            position = -1.2;
        _leadId = lead;
        flipTo(0);
    }

    // (`cards` itself, not `count`: this runs in cards' change handler,
    // where a binding on it can lag.)
    function flipTo(i) {
        const n = cards.length;
        if (n === 0)
            return;
        target = Math.max(0, Math.min(n - 1, i));
        flipping.from = position;
        flipping.to = target;
        flipping.restart();
    }

    function flipBy(n) {
        flipTo(Math.round(target) + n);
    }

    NumberAnimation {
        id: flipping
        target: root
        property: "position"
        duration: 240
        easing.type: Easing.OutCubic
    }

    function goDrawer(by) {
        const from = searching ? Math.max(0, openDrawer) : drawerIndex;
        const to = Math.max(0, Math.min(drawers.length - 1, from + by));
        if (searching)
            clearQuery();
        drawerIndex = to;
    }

    function borrow() {
        if (app)
            launch(app, actionIndex >= 0 ? app.actions.slice(0, 3)[actionIndex] : null);
    }

    function cycleAction(by) {
        const n = app ? Math.min(3, app.actions.length) : 0;
        if (n > 0)
            actionIndex = (actionIndex + 1 + by + n + 1) % (n + 1) - 1;
    }

    function navKey(event) {
        switch (event.key) {
        case Qt.Key_Down:
            flipBy(1);
            return true;
        case Qt.Key_Up:
            flipBy(-1);
            return true;
        case Qt.Key_PageDown:
            flipBy(5);
            return true;
        case Qt.Key_PageUp:
            flipBy(-5);
            return true;
        case Qt.Key_Right:
        case Qt.Key_Tab:
            goDrawer(1);
            return true;
        case Qt.Key_Left:
            goDrawer(-1);
            return true;
        case Qt.Key_Backtab:
            cycleAction(1);
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            borrow();
            return true;
        }
        return false;
    }

    Component.onCompleted: refreshCards()

    // ── What's typed on a card ───────────────────────────────────────────────

    readonly property var dewey: [["WebBrowser", "004.678"], ["Email", "004.692"], ["InstantMessaging", "384.34"], ["Chat", "384.34"], ["TerminalEmulator", "005.437"], ["FileManager", "025.04"], ["TextEditor", "005.3"], ["IDE", "005.1"], ["Development", "005.1"], ["Photography", "770"], ["Graphics", "760"], ["Music", "780"], ["Audio", "781.4"], ["Video", "791.43"], ["AudioVideo", "791"], ["Game", "794.8"], ["Office", "651"], ["Math", "510"], ["Science", "500"], ["Education", "370"], ["Settings", "004.16"], ["System", "005.43"], ["Network", "004.6"], ["Utility", "640"]]

    function callNumber(a) {
        const c = a.categories ?? [];
        for (const row of dewey)
            if (c.includes(row[0]))
                return row[1];
        return "000";
    }

    function cutter(a) {
        return String(a.name).replace(/[^A-Za-z0-9]/g, "").slice(0, 3).toUpperCase();
    }

    // [heading, text] lines under the summary.
    function entryLines(a) {
        const lines = [];
        if (a.genericName)
            lines.push(["form", a.genericName]);
        const subjects = (a.categories ?? []).filter(c => !["GTK", "Qt", "KDE", "GNOME", "X-", "Application"].some(x => c.startsWith(x))).slice(0, 3);
        if (subjects.length > 0)
            lines.push(["subjects", subjects.join(" — ")]);
        lines.push(["shelf", a.exec]);
        if (a.terminal)
            lines.push(["room", "the reading room (" + Services.AppRegistry.terminal.replace(/^.*\//, "") + ")"]);
        return lines;
    }

    // ── Where things go ──────────────────────────────────────────────────────

    readonly property int cols: drawers.length > 24 ? 4 : 3
    readonly property int drawerRows: Math.ceil(drawers.length / cols)
    readonly property real cabPad: 16
    readonly property real crownH: 58
    readonly property real gap: 8
    readonly property real cabW: Math.round(Math.min(480, Math.max(330, freeW * 0.25)))
    readonly property real drawerW: (cabW - 2 * cabPad - (cols - 1) * gap) / cols
    readonly property real drawerH: Math.round(Math.max(44, Math.min(76, (freeH - 220 - crownH - (drawerRows - 1) * gap) / drawerRows)))
    readonly property real cabH: crownH + 2 * cabPad + drawerRows * drawerH + (drawerRows - 1) * gap
    readonly property real cabX: freeL + 56
    readonly property real cabY: Math.round(cy - cabH / 2)

    readonly property int behind: 7
    readonly property real rise: 30
    readonly property real trayL: cabX + cabW + 100
    readonly property real trayW: Math.max(380, Math.min(800, freeL + freeW - trayL - 80))
    readonly property real cardW: Math.round(Math.min(trayW - 60, (freeH - 260 - behind * rise) / 0.6))
    readonly property real cardH: Math.round(cardW * 0.6)
    readonly property real stackH: cardH + behind * rise + 54
    readonly property real frontX: Math.round(trayL + (trayW - cardW) / 2)
    readonly property real frontY: Math.round(cy - stackH / 2 + behind * rise + 10)

    // Materials.
    readonly property color wood: Colors.surface_container
    readonly property color face: Colors.surface_container_high
    readonly property color edge: Colors.withAlpha(light, 0.14)
    readonly property real r: ControlStyle.radius(5)

    // ── The cabinet ──────────────────────────────────────────────────────────

    Item {
        id: cabinet
        x: root.cabX
        y: root.cabY
        width: root.cabW
        height: root.cabH
        transform: Translate {
            x: -(1 - root.shown) * (root.cabW + 140)
        }

        // Its shadow and carcass.
        Rectangle {
            x: 8
            y: 12
            width: parent.width
            height: parent.height
            radius: root.r + 2
            color: Qt.rgba(0, 0, 0, 0.35)
        }

        Rectangle {
            anchors.fill: parent
            radius: root.r + 2
            color: root.wood
            border.width: 1
            border.color: root.edge
        }

        // The crown, with the catalogue's name on a plate.
        Rectangle {
            x: (parent.width - width) / 2
            y: 14
            width: Math.min(parent.width - 40, crownText.implicitWidth + 40)
            height: 32
            radius: root.r
            color: Colors.withAlpha(root.accent, 0.16)
            border.width: 1
            border.color: Colors.withAlpha(root.accent, 0.55)

            Text {
                id: crownText
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.parent.width - 70)
                text: root.label(root.word("launcher"))
                elide: Text.ElideRight
                font.family: root.uiFont
                font.pixelSize: 14
                font.letterSpacing: root.labelSpacing
                font.capitalization: ControlStyle.caps
                color: root.accent
            }
        }

        Rectangle {
            x: root.cabPad
            y: root.crownH - 4
            width: parent.width - 2 * root.cabPad
            height: 1
            color: root.edge
        }

        // The drawers.
        Repeater {
            model: root.drawers

            Item {
                id: drawer
                required property var modelData
                required property int index
                readonly property bool out: root.openDrawer === index
                readonly property bool hovered: drawerMouse.containsMouse
                x: root.cabPad + (index % root.cols) * (root.drawerW + root.gap)
                y: root.crownH + root.cabPad + Math.floor(index / root.cols) * (root.drawerH + root.gap)
                width: root.drawerW
                height: root.drawerH

                // The hole it's pulled out of.
                Rectangle {
                    anchors.fill: parent
                    radius: root.r
                    color: Qt.rgba(0, 0, 0, 0.45)
                    visible: drawer.out
                }

                Rectangle {
                    id: front
                    width: parent.width
                    height: parent.height
                    x: drawer.out ? 10 : drawer.hovered ? 3 : 0
                    y: drawer.out ? -3 : 0
                    radius: root.r
                    color: drawer.out ? Qt.tint(root.face, Colors.withAlpha(root.accent, 0.12)) : root.face
                    border.width: 1
                    border.color: drawer.out ? root.accent : root.edge

                    Behavior on x {
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.OutCubic
                        }
                    }

                    // The label holder.
                    Rectangle {
                        x: (parent.width - width) / 2
                        y: Math.round(parent.height * 0.14)
                        width: Math.round(parent.width * 0.5)
                        height: Math.round(parent.height * 0.44)
                        radius: Math.min(2, root.r)
                        color: drawer.out ? Colors.withAlpha(root.accent, 0.3) : Colors.withAlpha(root.light, 0.06)
                        border.width: 1
                        border.color: Colors.withAlpha(root.accent, drawer.out ? 0.9 : 0.45)

                        Text {
                            anchors.centerIn: parent
                            text: drawer.modelData.label
                            font.family: root.displayFont
                            font.pixelSize: Math.round(parent.height * 0.72)
                            font.weight: Font.DemiBold
                            color: drawer.out ? root.light : Colors.withAlpha(root.light, 0.85)
                        }
                    }

                    // The pull.
                    Rectangle {
                        x: (parent.width - width) / 2
                        y: Math.round(parent.height * 0.7)
                        width: Math.round(parent.width * 0.3)
                        height: Math.max(4, Math.round(parent.height * 0.1))
                        radius: height / 2
                        color: Colors.withAlpha(root.accent, drawer.out ? 0.95 : 0.55)
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 4
                        text: drawer.modelData.apps.length
                        font.family: root.monoFont
                        font.pixelSize: 9
                        color: Colors.withAlpha(root.light, 0.45)
                    }
                }

                MouseArea {
                    id: drawerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.clearQuery();
                        root.drawerIndex = drawer.index;
                    }
                }
            }
        }
    }

    // ── The drawer pulled out ────────────────────────────────────────────────

    Item {
        id: tray
        anchors.fill: parent
        opacity: root.shown
        transform: Translate {
            y: (1 - root.shown) * 90
        }

        // Inside the drawer: its floor and walls, going back.
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Colors.withAlpha(Colors.surface_container_lowest, 0.92)
                strokeColor: root.edge
                strokeWidth: 1
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap
                startX: root.frontX - 26
                startY: root.frontY + root.cardH

                PathLine {
                    x: root.frontX - 26 + 34
                    y: root.frontY - root.behind * root.rise - 18
                }
                PathLine {
                    x: root.frontX + root.cardW + 26 - 34
                    y: root.frontY - root.behind * root.rise - 18
                }
                PathLine {
                    x: root.frontX + root.cardW + 26
                    y: root.frontY + root.cardH
                }
            }
        }

        // The rod through the cards' holes.
        Rectangle {
            x: root.frontX + root.cardW / 2 - 3
            y: root.frontY - root.behind * root.rise + 40
            width: 6
            height: root.behind * root.rise + root.cardH - 40
            radius: 3
            color: Colors.withAlpha(root.accent, 0.35)
        }

        // The cards.
        Repeater {
            model: root.cards

            CatalogueCard {
                scene: root
            }
        }

        // Nothing filed under it.
        Text {
            visible: root.count === 0
            x: root.frontX
            y: root.frontY + root.cardH / 2 - height / 2
            width: root.cardW
            horizontalAlignment: Text.AlignHCenter
            text: root.word("launcherEmpty")
            font.family: root.bodyFont
            font.pixelSize: 22
            color: Colors.withAlpha(root.light, 0.6)
        }

        // The drawer's front: what's in it (or what's typed), and where in
        // it the front card is.
        Rectangle {
            id: drawerFront
            x: root.frontX - 30
            y: root.frontY + root.cardH - 14
            z: 400
            width: root.cardW + 60
            height: 72
            radius: root.r
            color: root.face
            border.width: 1
            border.color: root.edge

            Rectangle {
                id: holder
                x: (parent.width - width) / 2
                y: 9
                width: Math.max(170, Math.min(parent.width - 200, heading.implicitWidth + 40))
                height: 34
                radius: Math.min(2, root.r)
                color: Colors.withAlpha(root.accent, 0.2)
                border.width: 1
                border.color: Colors.withAlpha(root.accent, 0.8)

                Text {
                    id: heading
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, parent.width - 24)
                    text: root.typing ? "“" + root.query + "”" : root.drawerIndex < root.drawers.length ? root.drawers[root.drawerIndex].title : ""
                    elide: Text.ElideLeft
                    font.family: root.typing ? root.monoFont : root.displayFont
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                    color: root.light
                }

                // The caret, while typing.
                Rectangle {
                    visible: root.typing
                    x: heading.x + heading.width + 3
                    y: 8
                    width: 2
                    height: 18
                    color: root.accent

                    SequentialAnimation on opacity {
                        running: root.typing
                        loops: Animation.Infinite
                        NumberAnimation {
                            to: 0
                            duration: 530
                        }
                        NumberAnimation {
                            to: 1
                            duration: 530
                        }
                    }
                }
            }

            Text {
                visible: !root.typing
                anchors.left: holder.right
                anchors.leftMargin: 14
                anchors.verticalCenter: holder.verticalCenter
                text: root.word("launcherSearch") + " …"
                font.family: root.bodyFont
                font.pixelSize: 12
                color: Colors.withAlpha(root.light, 0.4)
            }

            // The pull.
            Rectangle {
                x: (parent.width - width) / 2
                y: 52
                width: 80
                height: 8
                radius: 4
                color: Colors.withAlpha(root.accent, 0.8)
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: holder.verticalCenter
                text: root.count > 0 ? (root.current + 1) + " / " + root.count : "0"
                font.family: root.monoFont
                font.pixelSize: 13
                color: Colors.withAlpha(root.light, 0.6)
            }

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: holder.verticalCenter
                text: root.label(root.typing ? "found" : "drawer")
                font.family: root.uiFont
                font.pixelSize: 11
                font.letterSpacing: root.labelSpacing
                font.capitalization: ControlStyle.caps
                color: Colors.withAlpha(root.accent, 0.85)
            }
        }
    }
}
