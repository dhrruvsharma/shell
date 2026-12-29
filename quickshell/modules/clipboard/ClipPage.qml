pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell
import qs.modules.customizer

// The first section: what's been copied, newest at the top.
ListView {
    id: page

    required property ClipHistory history
    required property Item scroll
    property string query: ""

    readonly property var found: {
        const q = page.query.trim().toLowerCase();
        return q === "" ? page.history.entries : page.history.entries.filter(e => e.preview.toLowerCase().includes(q));
    }
    readonly property int amount: page.found.length
    readonly property string noun: page.amount === 1 ? "clip" : "clips"
    readonly property bool blank: page.history.ready && page.amount === 0
    readonly property string blankText: page.history.entries.length === 0 ? ScrollStyle.word("empty") : ScrollStyle.word("none")
    readonly property string blankGlyph: "󰅍"
    // How far down it is, and how much is left below.
    readonly property real gone: page.contentY - page.originY
    readonly property real rest: Math.max(0, page.contentHeight - page.gone - page.height)

    // About the entry chosen, on the roll's label.
    readonly property string about: {
        const e = page.found[page.currentIndex];
        return !e?.isImage ? "" : [e.ext.toUpperCase(), e.w ? e.w + " × " + e.h : "", e.size].filter(t => t).join("  ·  ");
    }

    function choose(i) {
        page.currentIndex = i;
    }

    function step(dx, dy) {
        if (page.amount === 0)
            return;
        page.currentIndex = Math.max(0, Math.min(page.amount - 1, page.currentIndex + dy));
        glide.reveal(page.currentIndex);
    }

    function take() {
        const e = page.found[Math.max(0, page.currentIndex)];
        if (e)
            page.scroll.take(page.currentItem, () => page.history.copy(e));
    }

    onQueryChanged: glide.jump(page.originY)
    onFoundChanged: Qt.callLater(() => page.currentIndex = page.amount > 0 ? 0 : -1)

    clip: false
    interactive: true
    acceptedButtons: Qt.NoButton
    boundsBehavior: Flickable.StopAtBounds
    currentIndex: 0
    highlightFollowsCurrentItem: false
    cacheBuffer: 200
    model: ScriptModel {
        values: page.found
        objectProp: "clipId"
    }

    add: Transition {
        NumberAnimation {
            property: "opacity"
            from: 0
            to: 1
            duration: 160
        }
    }
    remove: Transition {
        NumberAnimation {
            property: "opacity"
            to: 0
            duration: 90
        }
    }
    displaced: Transition {
        NumberAnimation {
            property: "y"
            duration: 220
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            property: "opacity"
            to: 1
            duration: 120
        }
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

    delegate: ClipRow {
        width: page.width
        sheet: page
    }
}
