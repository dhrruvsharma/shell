pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick

// The picker's settings, kept in settings.json next to this config. The
// folder, command, API key and the chosen card's animation are set from the
// picker's gear; the Wallhaven filters from its chips; the live preview
// from its play button.
Singleton {
    id: root

    property alias wallpaperDir: settingsAdapter.wallpaperDir
    property alias wallpaperCommand: settingsAdapter.wallpaperCommand
    property alias wallpaperLivePreview: settingsAdapter.wallpaperLivePreview
    property alias wallpaperAnimateChoice: settingsAdapter.wallpaperAnimateChoice
    property alias wallpaperPickerDesign: settingsAdapter.wallpaperPickerDesign
    // Where the fan's hub sits on the screen's edge (fractions of its
    // width and height; the picker drags it there)
    property alias wallpaperFanHubX: settingsAdapter.wallpaperFanHubX
    property alias wallpaperFanHubY: settingsAdapter.wallpaperFanHubY
    property alias wallpaperSetStyle: settingsAdapter.wallpaperSetStyle
    // How a wallpaper chosen in the picker is set: "grow" (it grows into
    // the wallpaper, then the picker closes), "transition" (the picker
    // closes first and the wallpaper changes with its transition, in plain
    // view) or "stay" (set at once, the picker stays open). Unset, it
    // follows the older switch, wallpaperAnimateChoice.
    readonly property string wallpaperChoice: ["grow", "transition", "stay"].indexOf(wallpaperSetStyle) >= 0
        ? wallpaperSetStyle : (wallpaperAnimateChoice ? "grow" : "stay")
    property alias wallhavenApiKey: settingsAdapter.wallhavenApiKey
    property alias wallhavenCategories: settingsAdapter.wallhavenCategories
    property alias wallhavenPurity: settingsAdapter.wallhavenPurity
    property alias wallhavenSorting: settingsAdapter.wallhavenSorting
    property alias wallhavenOrder: settingsAdapter.wallhavenOrder
    property alias wallhavenTopRange: settingsAdapter.wallhavenTopRange
    property alias wallhavenAtleast: settingsAdapter.wallhavenAtleast
    property alias wallhavenRatios: settingsAdapter.wallhavenRatios

    Timer {
        id: writeTimer
        interval: 100
        onTriggered: settingsFile.writeAdapter()
    }

    Timer {
        id: reloadTimer
        interval: 100
        onTriggered: settingsFile.reload()
    }

    FileView {
        id: settingsFile
        path: Quickshell.shellPath("settings.json")
        watchChanges: true
        onFileChanged: reloadTimer.restart()
        onAdapterUpdated: writeTimer.restart()
        onLoadFailed: error => {
            if (error == FileViewError.FileNotFound)
                writeTimer.restart();
        }

        adapter: JsonAdapter {
            id: settingsAdapter
            property string wallpaperDir: "~/Pictures/wallpapers"
            // "" = Quickshell draws the wallpaper; else e.g. "swww img {}"
            property string wallpaperCommand: ""
            // Videos and animated pictures play in the preview
            property bool wallpaperLivePreview: false
            // The card set grows into the wallpaper (false: set straight
            // away, the deck stays open)
            property bool wallpaperAnimateChoice: true
            // The picker's look: "deck" (swatch cards held as a hand),
            // "fan" (blades of whole wallpapers opening from a hub) or
            // "carousel" (whole wallpapers round a ring in 3D)
            property string wallpaperPickerDesign: "deck"
            // The fan's hub: where on the edge (0..1 of the width, height)
            property real wallpaperFanHubX: 1
            property real wallpaperFanHubY: 0.5
            // "grow", "transition" or "stay" ("" = from the switch above)
            property string wallpaperSetStyle: ""
            property string wallhavenApiKey: ""
            property string wallhavenCategories: "111"
            property string wallhavenPurity: "100"
            property string wallhavenSorting: "toplist"
            property string wallhavenOrder: "desc"
            property string wallhavenTopRange: "1M"
            property string wallhavenAtleast: ""
            property string wallhavenRatios: ""
        }
    }
}
