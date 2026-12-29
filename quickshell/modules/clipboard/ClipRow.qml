import QtQuick
import qs.colors
import qs.components
import qs.modules.customizer

// One thing copied: the start of the text, or the picture pasted in. Press
// and pull to drag it out into another window.
Item {
    id: row

    required property Item sheet
    required property int index
    required property var modelData
    readonly property var entry: row.modelData
    readonly property bool current: ListView.isCurrentItem

    // A picture is shown whole, no larger than it is, up to 200 px of it.
    readonly property real pictureW: row.width - 16
    readonly property real pictureScale: row.entry.w > 0 ? Math.min(1, row.pictureW / row.entry.w) : 1
    readonly property real pictureH: row.entry.w > 0 ? Math.max(28, Math.min(200, row.entry.h * row.pictureScale)) : Math.min(200, row.width * 0.6)

    height: row.entry.isImage ? row.pictureH + 18 : Math.max(38, words.implicitHeight + 19)

    // Ruled off from the next.
    Rectangle {
        visible: row.index < row.sheet.amount - 1
        anchors.bottom: parent.bottom
        x: 8
        width: parent.width - 16
        height: 1
        color: BookStyle.line
        opacity: 0.55
    }

    Item {
        id: inked
        anchors.fill: parent
        opacity: row.sheet.scroll.inkAt(row.y + row.height * 0.5 - row.sheet.contentY)

        // Pressed, it's a slip of its own, as it's carried off.
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            visible: area.pressed
            radius: Math.min(BookStyle.b.radius ?? 0, 6)
            color: BookStyle.paper
            border.width: 1
            border.color: Colors.withAlpha(BookStyle.accent, 0.7)
        }

        BookText {
            id: words
            visible: !row.entry.isImage
            x: 10
            y: 9
            width: parent.width - 20
            text: row.entry.isImage ? "" : row.entry.preview
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            maximumLineCount: 10
            elide: Text.ElideRight
            color: row.current ? BookStyle.ink : Colors.withAlpha(BookStyle.ink, 0.82)
        }

        Loader {
            active: row.entry.isImage
            anchors.fill: parent
            sourceComponent: picture
        }
    }

    Component {
        id: picture

        Item {
            // A print, mounted: a hairline round it and its shadow below.
            Rectangle {
                x: photo.x - 1
                y: photo.y - 1
                width: photo.width + 2
                height: photo.height + 2
                color: BookStyle.well
                border.width: 1
                border.color: row.current ? BookStyle.accent : BookStyle.line

                BookText {
                    anchors.centerIn: parent
                    visible: photo.status !== Image.Ready
                    text: "🖼"
                    font.family: "Noto Color Emoji"
                    font.pixelSize: 22
                    opacity: 0.5
                }
            }

            Image {
                id: photo
                x: 8
                y: 9
                width: row.entry.w > 0 ? Math.max(28, Math.min(row.pictureW, row.entry.w * row.pictureScale)) : row.pictureW
                height: row.pictureH
                source: row.sheet.history.pictures[row.entry.clipId] ? "file://" + row.sheet.history.pictures[row.entry.clipId] : ""
                // Decoded at the size it's shown: a screenshot is otherwise
                // held at full resolution.
                sourceSize.width: Math.ceil(width * Screen.devicePixelRatio)
                fillMode: Image.PreserveAspectCrop
                verticalAlignment: Image.AlignTop
                asynchronous: true
                cache: false
                mipmap: true
                opacity: status === Image.Ready ? 1 : 0

                Component.onCompleted: row.sheet.history.wantPicture(row.entry)

                Behavior on opacity {
                    NumberAnimation {
                        duration: 180
                    }
                }
            }
        }
    }

    // What the pointer drags: a stand-in, as the row itself stays put.
    Item {
        id: puppet
        width: 1
        height: 1
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.proposedAction: Qt.CopyAction
        Drag.mimeData: row.sheet.history.dragMime
        Drag.active: area.drag.active && row.sheet.history.dragReady && row.sheet.history.dragId === row.entry.clipId
        Drag.onDragStarted: row.sheet.scroll.dragging = true
        Drag.onDragFinished: action => {
            puppet.x = 0;
            puppet.y = 0;
            row.sheet.scroll.letGo(action);
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        drag.target: puppet
        onPositionChanged: mouse => {
            if (!pressed && row.sheet.scroll.pointerMoved(area, mouse))
                row.sheet.choose(row.index);
        }
        onPressed: {
            row.sheet.choose(row.index);
            row.sheet.history.prepareDrag(row.entry);
            const w = Math.min(row.width, 240);
            inked.grabToImage(shot => puppet.Drag.imageSource = shot.url, Qt.size(w, w * row.height / row.width));
        }
        onClicked: row.sheet.take()
    }
}
