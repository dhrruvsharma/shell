pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Which launcher SUPER+R opens (modules/launcher):
//   - dial: a great wheel rolled out of the left edge, the apps on its rim,
//     its face the desktop theme's own object;
//   - trie: the apps' names as a tree growing out of the left edge, one
//     letter to a branch; typing walks down it and the branches it rules
//     out wither;
//   - catalogue: a library's card catalogue, a drawer to a letter, one
//     index card to an app; typing pulls the drawer and flips to the card.
// Ctrl+Tab in the launcher, the customizer (chapter I) or
// `qs ipc call launcherWindow style <id>` switch it.
//
// Settings: ~/.config/quickshell/launcher.json.
Singleton {
    id: root

    readonly property var styles: [
        { id: "dial", label: "Wheel" },
        { id: "trie", label: "Trie" },
        { id: "catalogue", label: "Card catalogue" }
    ]
    readonly property var ids: styles.map(s => s.id)
    readonly property string style: ids.includes(adapter.style) ? adapter.style : "trie"

    function setStyle(id) {
        if (root.ids.includes(id))
            adapter.style = id;
    }

    function cycle() {
        root.setStyle(root.ids[(root.ids.indexOf(root.style) + 1) % root.ids.length]);
    }

    function labelOf(id) {
        return (styles.find(s => s.id === id) ?? styles[0]).label;
    }

    property double _quietUntil: 0

    Timer {
        id: writeTimer
        interval: 150
        onTriggered: {
            root._quietUntil = Date.now() + 600;
            settingsFile.writeAdapter();
        }
    }

    FileView {
        id: settingsFile
        path: Quickshell.env("HOME") + "/.config/quickshell/launcher.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: {
            if (Date.now() > root._quietUntil)
                reload();
        }
        onAdapterUpdated: writeTimer.restart()

        adapter: JsonAdapter {
            id: adapter
            property string style: "trie"
        }
    }
}
