pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import qs.colors
import qs.components
import qs.services as Services

// Standalone bar controls (Omarchy test branch).
// Use the actual Edge Line panes, not another implementation of the
// audio controls or notification service.
Item {
    id: root
    anchors.fill: parent
    visible: false
    opacity: appearance

    property bool opened: false
    property string paneId: "sound"
    property real appearance: 0
    readonly property alias inputCard: card
    readonly property real edgeGap: 8
    readonly property real pad: 16
    readonly property real leftInset: Services.BarLayout.reserveLeft + edgeGap
    readonly property real rightInset: Services.BarLayout.reserveRight + edgeGap
    readonly property real topInset: Services.BarLayout.reserveTop + edgeGap
    readonly property real bottomInset: Services.BarLayout.reserveBottom + edgeGap
    readonly property real availableW: Math.max(1, width - leftInset - rightInset)
    readonly property real availableH: Math.max(1, height - topInset - bottomInset)
    readonly property real naturalW: contentLoader.item
        ? contentLoader.item.implicitWidth : (paneId === "sound" ? 316 : 336)
    readonly property real naturalH: contentLoader.item
        ? contentLoader.item.implicitHeight : 150

    function close() {
        root.opened = false;
    }

    onOpenedChanged: {
        if (root.opened) {
            closeFade.stop();
            root.visible = true;
            openFade.restart();
            controlsFocus.forceActiveFocus();
        } else {
            openFade.stop();
            if (root.visible)
                closeFade.restart();
        }
    }

    // The shell's existing outside-click surface handles the area around
    // the card, including clicks on other monitors. This scrim is visual only.
    Rectangle {
        anchors.fill: parent
        color: Colors.scrim
        opacity: 0.32
    }

    Card {
        id: card
        width: Math.min(root.availableW, root.naturalW + 2 * root.pad)
        height: Math.min(root.availableH, Math.max(1, root.naturalH) + 2 * root.pad)
        x: Services.BarLayout.atLeft ? root.leftInset : root.width - root.rightInset - width
        y: Services.BarLayout.atBottom ? root.height - root.bottomInset - height : root.topInset
        radius: Services.DesktopTheme.rad(22)
        color: Colors.surface_container

        PanelDecor {
            radius: card.radius
            title: root.paneId
        }

        // Non-interactive parts of the card must not count as outside clicks.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        FocusScope {
            id: controlsFocus
            anchors.fill: parent
            anchors.margins: root.pad
            focus: root.opened
            Keys.onEscapePressed: root.close()

            Flickable {
                id: viewport
                anchors.fill: parent
                clip: true
                contentWidth: width
                contentHeight: Math.max(height, root.naturalH)
                interactive: contentHeight > height + 1
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    policy: viewport.interactive ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                }

                Loader {
                    id: contentLoader
                    width: viewport.width
                    height: viewport.contentHeight
                    active: root.visible
                    sourceComponent: root.paneId === "sound" ? soundPane : notificationsPane
                }
            }
        }
    }

    Component {
        id: soundPane
        SoundPane {}
    }

    Component {
        id: notificationsPane
        NotificationsPane {
            closePopup: () => root.close()
        }
    }

    NumberAnimation {
        id: openFade
        target: root
        property: "appearance"
        to: 1
        duration: 180
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: closeFade
        target: root
        property: "appearance"
        to: 0
        duration: 140
        easing.type: Easing.InCubic
        onFinished: if (!root.opened) root.visible = false
    }
}
