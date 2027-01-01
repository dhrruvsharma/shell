pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.modules.customizer

// The second section: every emoji, by what it's called.
GridView {
    id: page

    required property Item scroll
    property string query: ""

    // Read when the scroll's run on to here, and let go with it.
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/quickshell/files/emoji.json"
        blockLoading: true
    }

    readonly property var all: {
        try {
            const read = JSON.parse(file.text());
            return Object.keys(read).map(e => ({ emoji: e, name: read[e].name, category: read[e].group }));
        } catch (e) {
            return [];
        }
    }
    readonly property var found: {
        const q = page.query.trim().toLowerCase();
        return q === "" ? page.all : page.all.filter(e => e.name.toLowerCase().includes(q) || e.category.toLowerCase().includes(q) || e.emoji === q);
    }
    readonly property int amount: page.found.length
    readonly property string noun: "emoji"
    readonly property bool blank: page.amount === 0
    readonly property string blankText: "No emoji found"
    readonly property string blankGlyph: "󰞅"
    readonly property real gone: page.contentY - page.originY
    readonly property real rest: Math.max(0, page.contentHeight - page.gone - page.height)
    readonly property string about: {
        const e = page.found[page.currentIndex];
        return e ? e.name + "  ·  " + e.category : "";
    }
    readonly property int columns: 6
    readonly property bool sideways: true
    readonly property int leap: 6

    function choose(i) {
        page.currentIndex = i;
    }

    function step(dx, dy) {
        if (page.amount === 0)
            return;
        page.currentIndex = Math.max(0, Math.min(page.amount - 1, page.currentIndex + dx + dy * page.columns));
        glide.reveal(page.currentIndex);
    }

    function take() {
        const e = page.found[Math.max(0, page.currentIndex)];
        if (e)
            page.scroll.take(page.currentItem, () => page.scroll.history.copyText(e.emoji));
    }

    onQueryChanged: glide.jump(page.originY)
    onFoundChanged: Qt.callLater(() => page.currentIndex = page.amount > 0 ? 0 : -1)

    acceptedButtons: Qt.NoButton
    boundsBehavior: Flickable.StopAtBounds
    cellWidth: Math.floor(page.width / page.columns)
    cellHeight: 54
    currentIndex: 0
    highlightFollowsCurrentItem: false
    cacheBuffer: 108
    model: page.found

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

    delegate: Item {
        id: cell

        required property int index
        required property var modelData
        readonly property bool current: GridView.isCurrentItem

        width: page.cellWidth
        height: page.cellHeight
        opacity: page.scroll.inkAt(cell.y + cell.height * 0.5 - page.contentY)

        Text {
            anchors.centerIn: parent
            text: cell.modelData.emoji
            textFormat: Text.PlainText
            font.family: "Noto Color Emoji"
            font.pixelSize: 30
            scale: cell.current ? 1.04 : 0.84

            Behavior on scale {
                NumberAnimation {
                    duration: 170
                    easing.type: Easing.OutBack
                }
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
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
