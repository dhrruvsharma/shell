pragma ComponentBehavior: Bound
import QtQuick
import qs.services as Services

// The app launcher: SUPER+R, the left screen edge, or
// `qs ipc call launcherWindow toggle`. It comes in one of three styles
// (Services.LauncherStyle; Ctrl+Tab inside switches): a great wheel rolled
// out of the left edge with the apps on its rim (LauncherDial), the apps as
// a trie growing out of the left edge (LauncherTrie), or a library's card
// catalogue (LauncherCatalogue). The scene is built for each opening and
// dropped once it has played out, so nothing of it stays behind the closed
// launcher.
Item {
    id: root

    // Up, or on its way out (the panels' surface is full screen meanwhile).
    property bool isOpen: false
    // Playing its way out.
    property bool closing: false
    // What's typed, kept across a switch of style.
    property string carryQuery: ""
    // The style was switched while it was up (the new scene skips darkening
    // the desktop again).
    property bool restyled: false

    anchors.fill: parent
    enabled: isOpen && !closing

    function toggle() {
        if (isOpen && !closing)
            close();
        else
            open();
    }

    function open() {
        if (isOpen && !closing)
            return;
        if (!isOpen) {
            carryQuery = "";
            restyled = false;
        }
        // (back from closing, the scene plays itself in again)
        closing = false;
        isOpen = true;
    }

    function close() {
        if (!isOpen || closing)
            return;
        closing = true;
    }

    // The scene has played out.
    function closed() {
        closing = false;
        isOpen = false;
    }

    Connections {
        target: Services.LauncherStyle

        function onStyleChanged() {
            if (root.isOpen)
                root.restyled = true;
        }
    }

    Loader {
        anchors.fill: parent
        active: root.isOpen
        focus: true
        sourceComponent: ({
                dial: dial,
                trie: trie,
                catalogue: catalogue
            })[Services.LauncherStyle.style] ?? trie
    }

    Component {
        id: dial

        LauncherDial {
            launcher: root
        }
    }

    Component {
        id: trie

        LauncherTrie {
            launcher: root
        }
    }

    Component {
        id: catalogue

        LauncherCatalogue {
            launcher: root
        }
    }
}
