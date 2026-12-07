pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.colors
import qs.modules.control
import qs.services as Services
import "AppTrie.js" as AppTrie

// The launcher as a trie: the apps' names grow out of a seed at the left
// edge of the screen, a letter to a branch (AppTrie.js). What's typed is
// the trunk, a knot for each letter; the tree fans out from its tip to the
// apps those letters can still lead to, the most used branches thickest.
// Each letter typed walks a step down, the branches it rules out wither,
// and what's left grows towards the middle; Backspace or ← climbs back.
// Every app is filed under several roots (its name, the words of it, its
// command, what it is, its keywords), so "code" finds Visual Studio Code
// and "browser" every browser. Branches that don't fit open as buds.
//
// Typing off the tree leaves the last letters a dead, drooping twig, with
// the nearest matches (AppRegistry.search) grafted on in dashes.
LauncherStage {
    id: root

    hints: "type to walk the branches    ↑ ↓  choose    ⇥ →  on to the fork    ←  back a fork    ↵  open    ⇧⇥  actions    esc  close"
    keyHandler: event => root.navKey(event)
    // The tree regrows once a quick run of letters pauses.
    debounce: 70
    wheelHandler: wheel => root.moveSel(wheel.angleDelta.y > 0 ? -1 : 1)

    // How the theme draws its branches.
    readonly property string branchStyle: ({
            hud: "circuit",
            terminal: "circuit",
            cyberpunk: "circuit",
            artdeco: "circuit",
            gothic: "chart",
            newspaper: "chart",
            wasteland: "chart",
            siege: "chart",
            cosmos: "constellation",
            observatory: "constellation",
            abyss: "constellation"
        })[themeId] ?? "organic"

    // ── The tree ─────────────────────────────────────────────────────────────

    // Built for each opening (the scene is), so the weights are today's.
    readonly property var trie: AppTrie.build(Services.AppRegistry.apps, a => 1 + Services.AppRegistry.usageWeight(a) / 40)
    readonly property var walked: AppTrie.walk(trie, settledQuery)
    readonly property string typed: walked.typed
    readonly property int matched: walked.matched

    // What's below where the query stands (AppTrie.view), or, off the tree,
    // the apps grafted on.
    property var tree: null
    property bool dead: false
    property var grafts: []
    // The rows' keys, top to bottom, and the chosen one.
    property var rows: []
    property string selKey: ""
    readonly property var selApp: selKey.length > 1 && selKey[0] !== "N" ? trie.byId[selKey.slice(1)] ?? null : null
    readonly property var actions: selApp ? selApp.actions.slice(0, 4) : []
    property int actionIndex: -1
    onSelKeyChanged: actionIndex = -1

    // ── Where things go ──────────────────────────────────────────────────────

    // (All read `walked` itself: bindings on it can lag inside its own
    // change handler, where the tree is rebuilt.)
    readonly property real seedX: freeL + 72
    readonly property real step: Math.min(30, freeW * 0.2 / Math.max(1, walked.typed.length))
    readonly property real colW: 140
    // Rows a fixed, roomy distance apart; more than fit scroll past the
    // trunk like the wheel's rim. Buds open while there are fewer rows than
    // this.
    readonly property int budget: 40
    readonly property real rowH: 56

    function knotX(i) {
        return seedX + 40 + i * Math.min(30, freeW * 0.2 / Math.max(1, walked.typed.length));
    }

    // Letters past the tree's end droop, more each one.
    function knotY(i) {
        const m = walked.matched;
        return i < m ? cy : cy + Math.pow(i - m + 1, 1.4) * 7;
    }

    readonly property real tipX: walked.typed.length > 0 ? knotX(walked.typed.length - 1) : seedX
    readonly property real tipY: walked.typed.length > 0 ? knotY(walked.typed.length - 1) : cy

    function originX() {
        return dead ? (walked.typed.length > 0 ? knotX(walked.typed.length - 1) : seedX) : walked.matched > 0 ? knotX(walked.matched - 1) : seedX;
    }

    function originY() {
        return dead && walked.typed.length > 0 ? knotY(walked.typed.length - 1) : cy;
    }

    // ── Building and laying out ──────────────────────────────────────────────

    onWalkedChanged: rebuild()
    onFreeHChanged: rebuild()
    Component.onCompleted: rebuild()

    function rebuild() {
        if (!trie)
            return;
        const w = walked;
        const v = AppTrie.view(trie, w.node, budget);
        dead = w.matched < w.typed.length || v.rows === 0;
        tree = v;
        if (dead) {
            const found = w.typed.trim().length > 0 ? Services.AppRegistry.search(settledQuery).slice(0, 12) : [];
            grafts = found.map(a => ({
                        kind: "leaf",
                        key: "G" + a.id,
                        path: "",
                        label: "",
                        ids: [a.id],
                        w: 1
                    }));
        } else {
            grafts = [];
        }
        relayout(true);
    }

    // The row to choose when the query changes: the most used app if it's
    // showing, else the bud it's in, else the first row.
    function defaultSel(nodes) {
        if (dead)
            return grafts.length > 0 ? grafts[0].key : "";
        const best = tree.best;
        if (nodes.some(n => n.key === "L" + best))
            return "L" + best;
        const bud = nodes.find(n => n.kind === "bud" && n.ids.includes(best));
        return bud ? bud.key : nodes.length > 0 ? nodes[0].key : "";
    }

    function relayout(fresh) {
        const top = dead ? grafts : tree.top;
        const count = dead ? grafts.length : tree.rows;
        const room = freeH - 200;
        const ox = originX();
        const oy = originY();
        // A first pass to see what's on show, so the choice can be kept.
        let probe = AppTrie.place(top, {
            x: ox,
            y: oy,
            colW: colW,
            rowH: rowH,
            selH: rowH,
            room: room,
            sel: ""
        });
        let sel = selKey;
        if (fresh || !probe.rows.includes(sel))
            sel = defaultSel(probe.nodes.filter(n => n.kind !== "inner"));
        const app = sel.length > 1 && sel[0] !== "N" ? trie.byId[sel.slice(1)] : null;
        const selH = app ? Math.max(rowH, 60) + ((app.comment || app.genericName) ? 24 : 0) + (app.actions.length > 0 || app.terminal ? 36 : 0) + 12 : rowH;
        const placed = AppTrie.place(top, {
            x: ox,
            y: oy,
            colW: colW,
            rowH: rowH,
            selH: selH,
            room: room,
            sel: sel
        });
        selKey = sel;
        rows = placed.rows;
        sync(placed.nodes);
    }

    function roles(n) {
        const total = dead ? 1 : Math.max(1, tree.total);
        return {
            nkey: n.key,
            kind: n.kind,
            path: n.path,
            label: n.label,
            depth: n.depth,
            nx: n.x,
            ny: n.y,
            px: n.px,
            py: n.py,
            wn: dead ? 0.3 : Math.min(1, n.w / total),
            lit: n.lit,
            sel: n.sel,
            appId: n.kind === "leaf" ? n.ids[0] : "",
            count: n.ids.length,
            icons: n.ids.slice(0, 3).join("\n"),
            graft: n.key[0] === "G",
            gone: false
        };
    }

    // Brings the model in line with `nodes`: what stays glides to its new
    // place, what's new grows, what's gone withers (and is dropped after).
    function sync(nodes) {
        const want = {};
        for (const n of nodes)
            want[n.key] = n;
        const kept = {};
        for (let i = 0; i < branches.count; i++) {
            const k = branches.get(i).nkey;
            const n = want[k];
            if (n) {
                branches.set(i, roles(n));
                kept[k] = true;
            } else if (!branches.get(i).gone) {
                branches.setProperty(i, "gone", true);
            }
        }
        for (const n of nodes)
            if (!kept[n.key])
                branches.append(roles(n));
        reap.restart();
    }

    ListModel {
        id: branches
    }

    Timer {
        id: reap
        interval: 320
        onTriggered: {
            for (let i = branches.count - 1; i >= 0; i--)
                if (branches.get(i).gone)
                    branches.remove(i);
        }
    }

    // ── Keys ─────────────────────────────────────────────────────────────────

    function moveSel(by) {
        if (rows.length === 0)
            return;
        const at = rows.indexOf(selKey);
        const to = Math.max(0, Math.min(rows.length - 1, (at < 0 ? 0 : at) + by));
        if (rows[to] !== selKey) {
            selKey = rows[to];
            relayout(false);
        }
    }

    // On along the chosen row to the next fork (or right to its app).
    function complete() {
        if (dead) {
            if (selApp)
                setQuery(AppTrie.keyOf(selApp.name));
            return;
        }
        let k = selKey;
        let n = findNode(k);
        while (n && n.parentKey !== "") {
            k = n.parentKey;
            n = findNode(k);
        }
        if (n && n.path.length > typed.length)
            setQuery(n.path);
    }

    function findNode(k) {
        for (let i = 0; i < branches.count; i++) {
            const r = branches.get(i);
            if (r.nkey === k && !r.gone)
                return { path: r.path, parentKey: parentOf[k] ?? "" };
        }
        return null;
    }

    // Each node's parent, from the last layout.
    readonly property var parentOf: {
        const map = {};
        const top = dead ? grafts : tree ? tree.top : [];
        const walk = (list, parent) => {
            for (const d of list) {
                map[d.key] = parent;
                if (d.kind === "inner")
                    walk(d.children, d.key);
            }
        };
        walk(top, "");
        return map;
    }

    // Back up to the fork above (or off the dead twig first).
    function climb() {
        if (typed.length === 0)
            return;
        if (dead && matched < typed.length)
            setQuery(typed.slice(0, matched));
        else
            setQuery(AppTrie.forkAbove(walked.node).path);
    }

    function cycleAction(by) {
        const n = actions.length;
        if (n > 0)
            actionIndex = (actionIndex + 1 + by + n + 1) % (n + 1) - 1;
    }

    function activate() {
        if (selApp)
            launch(selApp, actionIndex >= 0 ? actions[actionIndex] : null);
        else if (selKey[0] === "N")
            setQuery(selKey.slice(1));

    }

    function navKey(event) {
        switch (event.key) {
        case Qt.Key_Down:
            moveSel(1);
            return true;
        case Qt.Key_Up:
            moveSel(-1);
            return true;
        case Qt.Key_PageDown:
            moveSel(6);
            return true;
        case Qt.Key_PageUp:
            moveSel(-6);
            return true;
        case Qt.Key_Tab:
        case Qt.Key_Right:
            complete();
            return true;
        case Qt.Key_Backtab:
            cycleAction(1);
            return true;
        case Qt.Key_Left:
            climb();
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            activate();
            return true;
        }
        return false;
    }

    // ── The scene ────────────────────────────────────────────────────────────

    Item {
        id: grove
        anchors.fill: parent
        // In from the left edge.
        transform: Translate {
            x: -(1 - root.shown) * 160
        }
        opacity: root.shown

        // The trunk: the letters walked, then any past the tree's end,
        // dead and drooping.
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: root.accent
                strokeWidth: 4
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin

                PathSvg {
                    path: "M " + (root.seedX + 13) + " " + root.cy + " L " + (root.matched > 0 ? root.knotX(root.matched - 1) : root.seedX + 13) + " " + root.cy
                }
            }
        }

        Shape {
            anchors.fill: parent
            visible: root.matched < root.typed.length
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: Colors.withAlpha(root.danger, 0.75)
                strokeWidth: 2.5
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeStyle: ShapePath.DashLine
                dashPattern: [2, 2.5]

                PathSvg {
                    path: {
                        let d = "M " + (root.matched > 0 ? root.knotX(root.matched - 1) : root.seedX + 13) + " " + root.cy;
                        for (let i = root.matched; i < root.typed.length; i++)
                            d += " L " + root.knotX(i) + " " + root.knotY(i);
                        return d;
                    }
                }
            }
        }

        // The seed.
        Rectangle {
            x: root.seedX - 13
            y: root.cy - 13
            width: 26
            height: 26
            radius: root.branchStyle === "organic" || root.branchStyle === "constellation" ? 13 : root.branchStyle === "circuit" ? 3 : 0
            rotation: root.branchStyle === "circuit" ? 45 : 0
            color: Colors.withAlpha(root.accent, 0.22)
            border.width: 2
            border.color: root.accent

            MouseArea {
                anchors.fill: parent
                anchors.margins: -8
                cursorShape: Qt.PointingHandCursor
                onClicked: root.clearQuery()
            }
        }

        // What the tree holds below where the query stands, top left.
        Text {
            id: meta
            x: root.freeL + 40
            y: root.freeT + 28
            text: root.label(root.word("launcher")) + "   ·   " + (root.dead ? root.grafts.length : root.leafCount)
            font.family: root.uiFont
            font.pixelSize: 13
            font.letterSpacing: root.labelSpacing
            font.capitalization: ControlStyle.caps
            color: Colors.withAlpha(root.accent, 0.9)
        }

        // Before anything's typed, what to do.
        Text {
            x: meta.x
            y: meta.y + meta.height + 8
            visible: root.typed.length === 0
            text: root.word("launcherSearch")
            font.family: root.bodyFont
            font.pixelSize: 18
            color: Colors.withAlpha(root.light, 0.45)
        }

        // The letters typed, on their knots.
        Repeater {
            model: root.typed.split("")

            Item {
                id: knot
                required property string modelData
                required property int index
                readonly property bool alive: index < root.matched
                x: root.knotX(index)
                y: root.knotY(index)

                Rectangle {
                    x: -3.5
                    y: -3.5
                    width: 7
                    height: 7
                    radius: root.branchStyle === "organic" || root.branchStyle === "constellation" ? 3.5 : 0
                    color: knot.alive ? root.accent : root.danger
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -height - 6
                    text: knot.modelData === " " ? "␣" : knot.modelData
                    font.family: root.branchStyle === "circuit" ? root.monoFont : root.displayFont
                    font.pixelSize: 24
                    font.weight: Font.DemiBold
                    color: knot.alive ? root.light : Colors.withAlpha(root.danger, 0.85)
                    opacity: knot.modelData === " " ? 0.45 : 1
                }

                MouseArea {
                    x: -root.step / 2
                    y: -40
                    width: root.step
                    height: 48
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setQuery(root.typed.slice(0, knot.index + 1))
                }
            }
        }

        // The caret, after the last letter.
        Rectangle {
            x: root.tipX + (root.typed.length > 0 ? 14 : 22)
            y: root.tipY - 34
            width: 2
            height: 26
            color: root.accent

            SequentialAnimation on opacity {
                loops: Animation.Infinite
                NumberAnimation {
                    to: 0
                    duration: 530
                    easing.type: Easing.InOutQuad
                }
                NumberAnimation {
                    to: 1
                    duration: 530
                    easing.type: Easing.InOutQuad
                }
            }
        }

        // Off the tree with nothing near.
        Text {
            visible: root.dead && root.grafts.length === 0 && root.typed.length > 0
            x: root.tipX + 30
            y: root.tipY - height / 2
            text: root.word("launcherEmpty")
            font.family: root.bodyFont
            font.pixelSize: 18
            color: Colors.withAlpha(root.light, 0.55)
        }

        // The branches.
        Item {
            anchors.fill: parent

            Repeater {
                model: branches

                TrieNode {
                    scene: root
                }
            }
        }
    }

    // How many apps there are below where the query stands.
    readonly property int leafCount: tree ? countApps(tree.top) : 0

    function countApps(list) {
        let n = 0;
        for (const d of list)
            n += d.ids.length;
        return n;
    }
}
