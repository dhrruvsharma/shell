pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import qs.colors
import qs.modules.customizer
import qs.services as Services

// The fourth section: GIFs from KLIPY, trending or searched for, pasted onto
// the sheet in rows, each row made to fill its width. What's copied is a
// GIF's link (see services/Klipy). Until there's a key, the search slip takes
// one; a button on it changes the key, or forgets it.
Flickable {
    id: page

    required property Item scroll
    property string query: ""

    readonly property var klipy: Services.Klipy
    readonly property bool keyless: page.klipy.ready && (page.klipy.apiKey === "" || page.klipy.refused)
    // Another key's been asked for.
    property bool rekeying: false
    // The slip's for a key, not for searching: what's on it mustn't be sent.
    readonly property bool keying: page.keyless || page.rekeying
    readonly property bool offersKey: page.klipy.ready && !page.keying
    readonly property bool forgets: page.keying && page.klipy.apiKey !== ""
    readonly property string hint: page.rekeying ? "Paste a new KLIPY key" : page.keyless ? "Paste your KLIPY key" : "Search KLIPY"
    readonly property bool sideways: true
    readonly property int leap: 3

    readonly property var found: page.keying ? [] : page.klipy.items
    // Nothing to show yet, but there will be: blanks are laid out for it.
    readonly property bool waiting: !page.keying && page.found.length === 0 && page.klipy.error === "" && (page.klipy.loading || !page.asked)
    property bool asked: false
    readonly property int amount: page.found.length
    readonly property string noun: page.amount === 1 ? "GIF" : "GIFs"
    readonly property bool blank: page.amount === 0 && !page.waiting
    readonly property string blankText: page.rekeying ? "Your KLIPY key" : page.klipy.error !== "" ? page.klipy.error : page.keyless ? "GIFs need a KLIPY key" : "No GIFs found"
    readonly property string blankGlyph: "󰵸"
    readonly property real gone: page.contentY - page.originY
    readonly property real rest: Math.max(0, page.contentHeight - page.gone - page.height)
    readonly property string about: {
        if (page.rekeying)
            return "↵ save  ·  esc keep this one";
        if (page.keyless)
            return "free from partner.klipy.com  ·  ↵ save";
        if (page.klipy.error !== "")
            return page.amount > 0 ? page.klipy.error : "↵ try again  ·  esc close";
        if (page.amount === 0)
            return page.waiting ? "asking KLIPY…" : "";
        const e = page.found[page.currentIndex];
        return [e?.title, "via KLIPY"].filter(t => t).join("  ·  ");
    }

    // ── Asking ───────────────────────────────────────────────────────────────
    // Once what's written has been left alone for a moment.
    Timer {
        id: pause
        interval: 450
        onTriggered: page.ask()
    }
    function ask() {
        if (!page.klipy.ready || page.keying)
            return;
        page.klipy.load(page.query);
        page.asked = true;
    }
    onQueryChanged: if (!page.keying)
        pause.restart()
    onKeyingChanged: page.ask()
    Component.onCompleted: page.ask()
    Connections {
        target: page.klipy
        function onReadyChanged() {
            page.ask();
        }
        function onQueryChanged() {
            glide.jump(0);
            page.currentIndex = 0;
        }
    }

    readonly property bool nearFoot: page.amount > 0 && page.rest < 300
    // (Later: it seems so for a moment while the rows are being laid out.)
    onNearFootChanged: Qt.callLater(page.askMore)
    onAmountChanged: {
        page.currentIndex = Math.max(0, Math.min(page.amount - 1, page.currentIndex));
        Qt.callLater(page.askMore);
    }
    function askMore() {
        if (page.nearFoot)
            page.klipy.loadMore();
    }

    // ── Laying out ───────────────────────────────────────────────────────────
    readonly property real gap: 6
    readonly property real rowH: 112
    readonly property var blanks: [[4, 3], [1, 1], [16, 9], [4, 5], [1, 1], [4, 3], [16, 9], [1, 1]].map(s => ({ w: s[0], h: s[1] }))

    // { x, y, w, h, row } for each, in the order they came.
    readonly property var places: {
        const all = page.waiting ? page.blanks : page.found;
        const out = [];
        let y = 0, from = 0, sum = 0, row = 0;
        const lay = (to, full) => {
            const room = page.width - page.gap * (to - from - 1);
            const h = full ? room / sum : Math.min(page.rowH, room / sum);
            let x = 0;
            for (let i = from; i < to; i++) {
                const w = page.shape(all[i]) * h;
                out.push({ x: x, y: y, w: w, h: h, row: row });
                x += w + page.gap;
            }
            y += h + page.gap;
            row++;
            from = to;
            sum = 0;
        };
        for (let i = 0; i < all.length; i++) {
            const more = page.shape(all[i]);
            // With it the row may come out further from rowH than without.
            if (i > from) {
                const without = (page.width - page.gap * (i - from - 1)) / sum;
                const within = (page.width - page.gap * (i - from)) / (sum + more);
                if (within < page.rowH && without - page.rowH < page.rowH - within)
                    lay(i, true);
            }
            sum += more;
            if (sum * page.rowH + page.gap * (i - from) >= page.width)
                lay(i + 1, true);
        }
        if (from < all.length)
            lay(all.length, false);
        return out;
    }
    // Width over height, short of a sliver.
    function shape(e) {
        return Math.max(0.5, Math.min(3, e.w / e.h));
    }

    // ── Choosing ─────────────────────────────────────────────────────────────
    property int currentIndex: 0
    readonly property Item currentItem: {
        page.amount;
        return prints.count > page.currentIndex && page.amount > 0 ? prints.itemAt(page.currentIndex) : null;
    }

    function choose(i) {
        page.currentIndex = i;
    }

    function step(dx, dy) {
        if (page.amount === 0)
            return;
        let i = Math.max(0, Math.min(page.amount - 1, page.currentIndex + dx));
        if (dy !== 0) {
            // The one most nearly above or below, in the row that far off.
            const at = page.places[i];
            const row = Math.max(0, Math.min(page.places[page.amount - 1].row, at.row + dy));
            const off = p => Math.abs(p.x + p.w / 2 - at.x - at.w / 2);
            if (row !== at.row) {
                i = -1;
                page.places.forEach((p, n) => {
                    if (p.row === row && (i < 0 || off(p) < off(page.places[i])))
                        i = n;
                });
            }
        }
        page.currentIndex = i;
        const p = page.places[i];
        if (p.y < page.contentY)
            glide.to(p.y);
        else if (p.y + p.h > page.contentY + page.height)
            glide.to(p.y + p.h - page.height);
    }

    // ── The key ──────────────────────────────────────────────────────────────
    function askKey() {
        pause.stop();
        page.rekeying = true;
    }

    // Esc, while another key's asked for: back to the GIFs.
    function back() {
        if (!page.rekeying)
            return false;
        page.scroll.clearSearch();
        page.rekeying = false;
        return true;
    }

    function forget() {
        page.klipy.setKey("");
        page.rekeying = false;
    }

    function take() {
        if (page.keying) {
            const key = page.query.trim();
            if (key === "")
                return;
            // Off the slip first: it'd be searched for otherwise.
            page.scroll.clearSearch();
            page.klipy.setKey(key);
            page.rekeying = false;
            return;
        }
        if (page.amount === 0) {
            page.ask();
            return;
        }
        // What's on show is for what was written before.
        if (page.query.trim() !== page.klipy.query) {
            pause.stop();
            page.ask();
            return;
        }
        const e = page.found[page.currentIndex];
        if (e && !page.klipy.loading)
            page.scroll.take(page.currentItem, () => page.scroll.history.copyText(e.link));
    }

    acceptedButtons: Qt.NoButton
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: page.width
    contentHeight: {
        const last = page.places[page.places.length - 1];
        return last ? last.y + last.h : 0;
    }

    ScrollBar.vertical: ScrollBead {
        parent: page.parent
        view: page
    }

    Glide {
        id: glide
        view: page
    }

    RowMark {
        parent: page.contentItem
        z: -1
        target: page.currentItem
    }

    Repeater {
        id: prints
        model: page.places.length

        Item {
            id: cell

            required property int index
            readonly property var place: page.places[cell.index] ?? { x: 0, y: 0, w: 0, h: 0 }
            readonly property var gif: page.waiting ? null : page.found[cell.index] ?? null
            readonly property bool current: cell.gif !== null && page.currentIndex === cell.index
            // Loaded a little before it's reached, and let go well after.
            readonly property bool near: cell.y + cell.height > page.contentY - 160 && cell.y < page.contentY + page.height + 160
            readonly property bool seen: cell.y + cell.height > page.contentY && cell.y < page.contentY + page.height

            x: cell.place.x
            y: cell.place.y
            width: cell.place.w
            height: cell.place.h
            opacity: page.scroll.inkAt(cell.y + cell.height * 0.5 - page.contentY) * (page.klipy.loading && page.klipy.query !== page.klipy.shownFor && !page.waiting ? 0.45 : 1)

            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                color: BookStyle.well
                border.width: 1
                border.color: cell.current ? BookStyle.accent : BookStyle.line
            }

            Loader {
                anchors.fill: parent
                anchors.margins: 4
                active: cell.near && cell.gif !== null
                sourceComponent: AnimatedImage {
                    source: cell.gif?.preview ?? ""
                    paused: !cell.seen || page.scroll.phase !== "open"
                    fillMode: Image.PreserveAspectCrop
                    clip: true
                    asynchronous: true
                    opacity: status === Image.Ready ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 180
                        }
                    }
                }
            }

            MouseArea {
                id: area
                anchors.fill: parent
                enabled: cell.gif !== null
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: mouse => {
                    if (page.scroll.pointerMoved(area, mouse))
                        page.choose(cell.index);
                }
                onClicked: {
                    page.choose(cell.index);
                    page.take();
                }
            }
        }
    }
}
