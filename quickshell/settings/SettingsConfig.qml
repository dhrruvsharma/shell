pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property alias matugenScheme: settingsAdapter.matugenScheme
    property alias matugenTheme: settingsAdapter.matugenTheme
    property alias musicVisOn: settingsAdapter.musicVisOn
    property alias firstColor: settingsAdapter.firstColor
    property alias secondColor: settingsAdapter.secondColor
    property alias thirdColor: settingsAdapter.thirdColor
    property alias pinnedApps: settingsAdapter.pinnedApps
    property alias dock: settingsAdapter.dock
    property alias dockAutoHide: settingsAdapter.dockAutoHide
    property alias dockMusicPlayer: settingsAdapter.dockMusicPlayer

    // Wallpaper picker: the folder it lists (and saves downloads to; "~/"
    // allowed), the command that sets a wallpaper when another program
    // draws it, whether videos play in its preview, whether a card set
    // grows into the wallpaper (the picker closing after), and Wallhaven's
    // settings
    property alias wallpaperDir: settingsAdapter.wallpaperDir
    property alias wallpaperCommand: settingsAdapter.wallpaperCommand
    property alias wallpaperLivePreview: settingsAdapter.wallpaperLivePreview
    property alias wallpaperAnimateChoice: settingsAdapter.wallpaperAnimateChoice
    property alias wallpaperPickerDesign: settingsAdapter.wallpaperPickerDesign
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

    property alias appGrid: settingsAdapter.appGrid


    Timer {
        id: writeTimer
        interval: 100
        repeat: false
        onTriggered: settingsFile.writeAdapter()
    }

    Timer {
        id: reloadTimer
        interval: 100
        repeat: false
        onTriggered: settingsFile.reload()
    }

    FileView {

        id: settingsFile
        path: Quickshell.env("HOME") + "/.cache/quickshell/settings.json"
        watchChanges: true
        onFileChanged: reloadTimer.restart()
        onAdapterUpdated: writeTimer.restart()
        onLoadFailed: error => {
            if (error == FileViewError.FileNotFound) {
                writeTimer.restart()
            }
        }

        adapter: JsonAdapter {
            id: settingsAdapter
            property string matugenScheme: "scheme-content"
            property string matugenTheme: "Light"
            property bool musicVisOn: true
            property string firstColor: "#ffffff"
            property string secondColor: "#ffffff"
            property string thirdColor: "#fffff"
            property list<string> pinnedApps: []
            property bool dock: true
            property bool dockAutoHide: true
            property bool dockMusicPlayer: true

            property string wallpaperDir: "~/Pictures/wallpapers"
            // "" = Quickshell draws the wallpaper; else e.g. "swww img {}"
            property string wallpaperCommand: ""
            // Videos and animated pictures play in the picker's preview
            property bool wallpaperLivePreview: false
            // The card set grows into the wallpaper (false: set straight
            // away, the deck stays open)
            property bool wallpaperAnimateChoice: true
            // The picker's look: "deck" (swatch cards held as a hand) or
            // "fan" (blades of whole wallpapers opening from a hub)
            property string wallpaperPickerDesign: "deck"
            // "grow", "transition" or "stay" ("" = from the switch above)
            property string wallpaperSetStyle: ""

            // Wallhaven params
            property string wallhavenApiKey: "ugj2klyucx6IylJNxGQYu6sHyztDaav2"
            property string wallhavenCategories: "111"
            property string wallhavenPurity: "100"
            property string wallhavenSorting: "toplist"
            property string wallhavenOrder: "desc"
            property string wallhavenTopRange: "1M"
            property string wallhavenAtleast: ""
            property string wallhavenRatios: ""

            property bool appGrid: false
        }
    }
}