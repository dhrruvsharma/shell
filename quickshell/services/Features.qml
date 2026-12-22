// SPDX-License-Identifier: GPL-3.0-or-later
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Optional features that reach outside the shell's own surfaces, or stand in
// for something it already has. Each is off until it's turned on, in its
// chapter of the customizer's book or with
//   qs ipc call features set <name> true|false
// and the same on every distribution.
//
//   windowStyling   the desktop theme's window borders, corners and shadows,
//                   and the book's Windows chapter (DesktopTheme, WindowLook)
//   desktopEffects  the desktop theme's shader over the screen (DesktopTheme)
//   firefoxTheme    stylesheets for Firefox (FirefoxTheme)
//   workspaceDisc   the workspace disc, on the home display
//
// The panorama isn't here: its own setting (Panorama.switching) turns it on.
//
// Settings: ~/.config/quickshell/features.json.
Singleton {
    id: root

    readonly property var names: ["windowStyling", "desktopEffects", "firefoxTheme", "workspaceDisc"]

    // Whether the file has been read (or there is none). Until then all are off.
    property bool ready: false

    readonly property bool windowStyling: root.ready && adapter.windowStyling
    readonly property bool desktopEffects: root.ready && adapter.desktopEffects
    readonly property bool firefoxTheme: root.ready && adapter.firefoxTheme
    readonly property bool workspaceDisc: root.ready && adapter.workspaceDisc

    // Not a switch: the Firefox chrome/ folder with our stylesheets in it, so
    // that they can be taken out again whenever the feature is turned off.
    readonly property string firefoxDir: adapter.firefoxDir

    function set(name, on) {
        if (!root.ready || !root.names.includes(name))
            return false;
        if (adapter[name] !== !!on)
            adapter[name] = !!on;
        return true;
    }

    function setFirefoxDir(dir) {
        if (adapter.firefoxDir !== dir)
            adapter.firefoxDir = dir;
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
        path: Quickshell.env("HOME") + "/.config/quickshell/features.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: {
            if (Date.now() > root._quietUntil)
                reload();
        }
        onAdapterUpdated: writeTimer.restart()
        onLoaded: root.ready = true
        onLoadFailed: root.ready = true

        adapter: JsonAdapter {
            id: adapter
            property bool windowStyling: false
            property bool desktopEffects: false
            property bool firefoxTheme: false
            property bool workspaceDisc: false
            property string firefoxDir: ""
        }
    }

    // (in case neither signal came: the file was read before they were heard)
    Component.onCompleted: if (!root.ready) root.ready = true
}
