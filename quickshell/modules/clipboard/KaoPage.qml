pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.colors
import qs.modules.customizer

// The third section: kaomoji, by mood.
ListView {
    id: page

    required property Item scroll
    property string query: ""

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/quickshell/files/kaomoji.json"
        blockLoading: true
    }

    readonly property var all: {
        const out = [];
        try {
            for (const group of JSON.parse(file.text()))
                for (const cat of group.categories)
                    for (const text of cat.emoticons)
                        out.push({ text: text, group: group.name, category: cat.name });
        } catch (e) {
        }
        return out;
    }
    readonly property var found: {
        const q = page.query.trim().toLowerCase();
        return q === "" ? page.all : page.all.filter(e => e.text.toLowerCase().includes(q) || e.group.toLowerCase().includes(q) || e.category.toLowerCase().includes(q));
    }
    readonly property int amount: page.found.length
    readonly property string noun: "kaomoji"
    readonly property bool blank: page.amount === 0
    readonly property string blankText: "No kaomoji found"
    readonly property string blankGlyph: "󰙃"
    readonly property real gone: page.contentY - page.originY
    readonly property real rest: Math.max(0, page.contentHeight - page.gone - page.height)
    readonly property string about: ""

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
            page.scroll.take(page.currentItem, () => page.scroll.history.copyText(e.text));
    }

    onQueryChanged: glide.jump(page.originY)
    onFoundChanged: Qt.callLater(() => page.currentIndex = page.amount > 0 ? 0 : -1)

    acceptedButtons: Qt.NoButton
    boundsBehavior: Flickable.StopAtBounds
    currentIndex: 0
    highlightFollowsCurrentItem: false
    cacheBuffer: 120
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
        id: row

        required property int index
        required property var modelData
        readonly property bool current: ListView.isCurrentItem

        width: page.width
        height: 42
        opacity: page.scroll.inkAt(row.y + row.height * 0.5 - page.contentY)

        Rectangle {
            visible: row.index < page.amount - 1
            anchors.bottom: parent.bottom
            x: 8
            width: parent.width - 16
            height: 1
            color: BookStyle.line
            opacity: 0.55
        }

        Text {
            id: face
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 30 - mood.width
            text: row.modelData.text
            textFormat: Text.PlainText
            font.family: "Noto Sans"
            font.pixelSize: 15
            elide: Text.ElideRight
            color: row.current ? BookStyle.ink : Colors.withAlpha(BookStyle.ink, 0.82)
        }

        BookText {
            id: mood
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: row.modelData.category
            font.family: BookStyle.ui
            font.pixelSize: BookStyle.bodySize - 3
            font.capitalization: BookStyle.labelCaps
            font.letterSpacing: BookStyle.labelSpacing
            color: row.current ? BookStyle.accent : BookStyle.inkFaint
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: mouse => {
                if (page.scroll.pointerMoved(area, mouse))
                    page.choose(row.index);
            }
            onClicked: {
                page.choose(row.index);
                page.take();
            }
        }
    }
}
