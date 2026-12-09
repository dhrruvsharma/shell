pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import qs.colors
import qs.components
import qs.modules.lock
import qs.services
import qs.settings

// The wallpaper picker's settings (the gear in its head): the folder it
// lists, which Wallhaven downloads are saved to as well; the command that
// sets a wallpaper when another program draws it (swww, swaybg, …); a
// Wallhaven API key; the picker's look (the deck or the fan) and what
// setting a wallpaper does (grow in, close for the transition, or stay
// open). Each field applies on Enter: a folder once it's found (or made), a
// command after a try on the wallpaper on screen, a key after Wallhaven is
// asked whether it knows it. The choices apply as they're clicked.
//
// On the Wallpaper Engine tab (engineMode) it has that tab's settings
// instead: the Steam Web API key the Workshop is browsed with (checked with
// Steam, and kept outside the dotfiles, services/WorkshopWallpapers), and
// how linux-wallpaperengine draws (frame rate, sound).
Rectangle {
    id: card

    property real u: 1
    // The picker's try-on colours.
    property color surface: Colors.surface_container_low
    property color ink: Colors.on_surface
    property color muted: Colors.on_surface_variant
    property color accent: Colors.primary
    property color accentInk: Colors.on_primary
    // Wallpapers listed from the folder now set.
    property int wallpaperCount: 0
    // The Wallpaper Engine tab's settings rather than the rest.
    property bool engineMode: false

    signal closeRequested
    // The look chosen (the picker swaps it with its own animation).
    signal designPicked(string key)

    // "", "checking", "missing", "relative", "failed" or "saved"
    property string folderStatus: ""
    property string pendingFolder: ""
    // "", "running", "ok" or "failed"
    property string commandStatus: ""
    property string commandMessage: ""
    // "", "checking", "ok", "rejected" or "unreachable"
    property string keyStatus: ""
    property bool showKey: false
    // The Steam key's: "", "checking", "ok", "rejected" or "unreachable"
    property string steamKeyStatus: ""
    // "", "fetching", "failed"
    property string sdkStatus: ""

    readonly property bool folderEdited: folderField.text.trim().replace(/\/+$/, "") !== SettingsConfig.wallpaperDir
    readonly property bool commandEdited: commandField.text.trim() !== SettingsConfig.wallpaperCommand
    readonly property bool keyEdited: keyField.text.trim() !== SettingsConfig.wallhavenApiKey
    readonly property bool steamKeyEdited: steamKeyField.text.trim() !== WorkshopWallpapers.apiKey

    // Fresh fields each time it opens, the folder's ready to type over.
    function reset() {
        folderField.text = SettingsConfig.wallpaperDir;
        keyField.text = SettingsConfig.wallhavenApiKey;
        commandField.text = SettingsConfig.wallpaperCommand;
        commandStatus = "";
        folderStatus = "";
        keyStatus = "";
        showKey = false;
        steamKeyField.text = WorkshopWallpapers.apiKey;
        steamKeyStatus = "";
        sdkStatus = "";
        WorkshopWallpapers.checkSdk();
        const first = engineMode ? steamKeyField : folderField;
        first.forceActiveFocus();
        first.selectAll();
    }

    // Saved (outside the dotfiles), then checked: Steam answers a query
    // only with a key it knows.
    function applySteamKey() {
        const key = steamKeyField.text.trim();
        if (key !== WorkshopWallpapers.apiKey)
            WorkshopWallpapers.configure({ steamApiKey: key || null });
        steamKeyField.text = key;
        if (!key) {
            steamKeyStatus = "";
            return;
        }
        steamKeyStatus = "checking";
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || steamKeyField.text.trim() !== key)
                return;
            steamKeyStatus = xhr.status === 200 ? "ok" : xhr.status === 401 || xhr.status === 403 ? "rejected" : "unreachable";
            if (xhr.status === 200)
                WorkshopWallpapers.fetch(true);
        };
        xhr.open("GET", "https://api.steampowered.com/IPublishedFileService/QueryFiles/v1/?appid=431960&numperpage=1&key=" + encodeURIComponent(key));
        xhr.send();
    }

    // How linux-wallpaperengine draws: saved, and the wallpaper on screen
    // drawn again with it.
    function setEngine(changes) {
        WorkshopWallpapers.configure(changes);
        WallpaperEngine.restartEngine();
    }

    function applyFolder() {
        const typed = folderField.text.trim().replace(/\/+$/, "");
        if (!typed || typed === SettingsConfig.wallpaperDir) {
            folderField.text = SettingsConfig.wallpaperDir;
            folderStatus = "";
            return;
        }
        const abs = WallpaperEngine.expandHome(typed);
        if (!abs.startsWith("/")) {
            folderStatus = "relative";
            return;
        }
        pendingFolder = typed;
        folderStatus = "checking";
        folderCheck.exec(["test", "-d", abs]);
    }

    function createFolder() {
        folderStatus = "checking";
        folderMake.exec(["mkdir", "-p", WallpaperEngine.expandHome(pendingFolder)]);
    }

    function useFolder() {
        SettingsConfig.wallpaperDir = pendingFolder;
        folderField.text = pendingFolder;
        folderStatus = "saved";
    }

    // Saved, then tried on the wallpaper on screen. Emptied, Quickshell
    // draws the wallpaper again.
    function applyCommand() {
        const cmd = commandField.text.trim();
        SettingsConfig.wallpaperCommand = cmd;
        commandField.text = cmd;
        commandStatus = cmd && WallpaperEngine.current ? "running" : "";
        WallpaperEngine.runCommand(WallpaperEngine.current);
    }

    function applyKey() {
        const key = keyField.text.trim();
        if (key !== SettingsConfig.wallhavenApiKey)
            SettingsConfig.wallhavenApiKey = key;
        keyField.text = key;
        if (!key) {
            keyStatus = "";
            return;
        }
        keyStatus = "checking";
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || keyField.text.trim() !== key)
                return;
            keyStatus = xhr.status === 200 ? "ok" : xhr.status === 401 || xhr.status === 404 ? "rejected" : "unreachable";
        };
        // Wallhaven's account settings answer only to a valid key (an
        // unknown one gets a 404).
        xhr.open("GET", "https://wallhaven.cc/api/v1/settings?apikey=" + encodeURIComponent(key));
        xhr.send();
    }

    width: 460 * u
    height: body.implicitHeight + 40 * u
    radius: DesktopTheme.rad(20) * u
    color: Colors.withAlpha(surface, 0.95)
    border.width: 1
    border.color: Colors.withAlpha(ink, 0.12)

    Connections {
        target: WallpaperEngine
        function onCommandFinished(ok, message) {
            if (card.commandStatus !== "running")
                return;
            card.commandStatus = ok ? "ok" : "failed";
            card.commandMessage = message;
        }
    }

    Process {
        id: folderCheck
        onExited: code => {
            if (code === 0)
                card.useFolder();
            else
                card.folderStatus = "missing";
        }
    }

    Process {
        id: folderMake
        onExited: code => {
            if (code === 0)
                card.useFolder();
            else
                card.folderStatus = "failed";
        }
    }

    // Clicks stay on the card rather than reaching the deck under it.
    MouseArea {
        anchors.fill: parent
        onWheel: wheel => wheel.accepted = true
    }

    component Label: StyledText {
        font.pixelSize: 11 * card.u
        font.weight: Font.Bold
        font.letterSpacing: 1.2 * card.u
        color: card.muted
    }

    component Note: StyledText {
        width: parent.width
        wrapMode: Text.Wrap
        font.pixelSize: 12 * card.u
        color: card.muted
    }

    component Field: StyledTextField {
        width: parent.width
        height: 40 * card.u
        radius: DesktopTheme.rad(12) * card.u
        backgroundColor: Colors.withAlpha(card.ink, 0.06)
        borderColor: Colors.withAlpha(card.ink, 0.12)
        focusBorderColor: card.accent
        color: card.ink
        placeholderTextColor: Colors.withAlpha(card.muted, 0.7)
        selectionColor: Colors.withAlpha(card.accent, 0.4)
        selectedTextColor: card.ink
        font.pixelSize: 13 * card.u
        leftPadding: 14 * card.u
        rightPadding: 14 * card.u
        Keys.onEscapePressed: card.closeRequested()
    }

    component Chip: ClickableRect {
        id: chip

        property string label

        width: chipText.implicitWidth + 22 * card.u
        height: 28 * card.u
        radius: DesktopTheme.rad(14) * card.u
        color: chip.hovered ? Qt.lighter(card.accent, 1.08) : card.accent
        cursorShape: Qt.PointingHandCursor

        StyledText {
            id: chipText
            anchors.centerIn: parent
            text: chip.label
            font.pixelSize: 12 * card.u
            font.weight: Font.DemiBold
            color: card.accentInk
        }
    }

    Column {
        id: body

        x: 20 * card.u
        y: 20 * card.u
        width: parent.width - 40 * card.u
        spacing: 8 * card.u

        Item {
            width: parent.width
            height: 32 * card.u

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10 * card.u

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "settings"
                    filled: true
                    font.pixelSize: 20 * card.u
                    color: card.accent
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Picker settings"
                    font.pixelSize: 16 * card.u
                    font.weight: Font.Bold
                    color: card.ink
                }
            }

            ClickableRect {
                id: closeButton
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 32 * card.u
                height: 32 * card.u
                radius: height / 2
                color: closeButton.hovered ? Colors.withAlpha(card.ink, 0.1) : "transparent"
                cursorShape: Qt.PointingHandCursor
                onClicked: card.closeRequested()

                Glyph {
                    anchors.centerIn: parent
                    text: "close"
                    font.pixelSize: 18 * card.u
                    color: card.ink
                }
            }
        }

        Item {
            width: 1
            height: 4 * card.u
        }

        // ── The Wallpaper Engine tab's ──
        Column {
            width: parent.width
            spacing: 8 * card.u
            visible: card.engineMode

            Label {
                text: "STEAM WEB API KEY"
            }

            Item {
                width: parent.width
                height: steamKeyField.height

                Field {
                    id: steamKeyField
                    width: parent.width - steamEye.width - 8 * card.u
                    placeholderText: "To browse the Workshop"
                    echoMode: card.showKey ? TextInput.Normal : TextInput.Password
                    passwordCharacter: "•"
                    onAccepted: card.applySteamKey()
                    onTextEdited: card.steamKeyStatus = ""
                }

                ClickableRect {
                    id: steamEye
                    anchors.right: parent.right
                    width: 40 * card.u
                    height: 40 * card.u
                    radius: DesktopTheme.rad(12) * card.u
                    color: steamEye.hovered ? Colors.withAlpha(card.ink, 0.12) : Colors.withAlpha(card.ink, 0.06)
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.showKey = !card.showKey

                    Glyph {
                        anchors.centerIn: parent
                        text: card.showKey ? "visibility_off" : "visibility"
                        font.pixelSize: 18 * card.u
                        color: card.ink
                    }
                }
            }

            Note {
                text: card.steamKeyStatus === "checking" ? "Asking Steam…"
                    : card.steamKeyStatus === "ok" ? "Steam knows this key."
                    : card.steamKeyStatus === "rejected" ? "Steam doesn't accept this key."
                    : card.steamKeyStatus === "unreachable" ? "Saved, but Steam couldn't be reached to check it."
                    : card.steamKeyEdited ? (steamKeyField.text.trim() ? "Enter to save the key" : "Enter to remove the key")
                    : "From steamcommunity.com/dev/apikey. Kept in ~/.local/share/wallpaper-engine/config.json, outside your dotfiles."
                color: card.steamKeyStatus === "ok" ? card.accent : card.steamKeyStatus === "rejected" ? Colors.error : card.muted
            }

            Item {
                width: 1
                height: 8 * card.u
            }

            Label {
                text: "SUBSCRIBING"
            }

            Note {
                text: card.sdkStatus === "fetching" ? "Fetching Valve's Steamworks library…"
                    : card.sdkStatus === "failed" ? "Couldn't fetch it: " + WorkshopWallpapers.sdkError
                    : WorkshopWallpapers.sdkInstalled ? "Steam downloads what you subscribe to here, as it would for Wallpaper Engine itself: it needs the Steam client running and logged in."
                    : "Subscribing goes through the Steam client with Valve's Steamworks library (libsteam_api.so), which isn't here yet."
                color: card.sdkStatus === "failed" ? Colors.error : card.muted
            }

            Chip {
                visible: WorkshopWallpapers.sdkInstalled === false && card.sdkStatus !== "fetching"
                label: "Fetch it (from crates.io, hash-checked)"
                onClicked: {
                    card.sdkStatus = "fetching";
                    WorkshopWallpapers.fetchSdk(ok => card.sdkStatus = ok ? "" : "failed");
                }
            }

            Item {
                width: 1
                height: 8 * card.u
            }

            Label {
                text: "LINUX-WALLPAPERENGINE"
            }

            Note {
                visible: WorkshopWallpapers.playerInstalled === false
                text: "linux-wallpaperengine isn't installed (AUR: linux-wallpaperengine-git): only a still of each wallpaper is shown."
                color: Colors.error
            }

            Flow {
                width: parent.width
                spacing: 6 * card.u

                StyledText {
                    width: 70 * card.u
                    height: 28 * card.u
                    verticalAlignment: Text.AlignVCenter
                    text: "Frame rate"
                    font.pixelSize: 12 * card.u
                    color: card.ink
                }

                Repeater {
                    model: [15, 24, 30, 60]

                    ClickableRect {
                        id: fpsOption

                        required property int modelData
                        readonly property bool active: WorkshopWallpapers.fps === modelData

                        width: fpsText.implicitWidth + 22 * card.u
                        height: 28 * card.u
                        radius: DesktopTheme.rad(14) * card.u
                        color: active ? card.accent : fpsOption.hovered ? Colors.withAlpha(card.ink, 0.12) : Colors.withAlpha(card.ink, 0.06)
                        border.width: active ? 0 : 1
                        border.color: Colors.withAlpha(card.ink, 0.12)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.setEngine({ fps: fpsOption.modelData })

                        StyledText {
                            id: fpsText
                            anchors.centerIn: parent
                            text: fpsOption.modelData + " fps"
                            font.pixelSize: 12 * card.u
                            font.weight: Font.DemiBold
                            color: fpsOption.active ? card.accentInk : card.ink
                        }
                    }
                }
            }

            Flow {
                width: parent.width
                spacing: 6 * card.u

                StyledText {
                    width: 70 * card.u
                    height: 28 * card.u
                    verticalAlignment: Text.AlignVCenter
                    text: "Sound"
                    font.pixelSize: 12 * card.u
                    color: card.ink
                }

                Repeater {
                    model: [0, 15, 30, 60]

                    ClickableRect {
                        id: soundOption

                        required property int modelData
                        readonly property bool active: WorkshopWallpapers.volume === modelData

                        width: soundText.implicitWidth + 22 * card.u
                        height: 28 * card.u
                        radius: DesktopTheme.rad(14) * card.u
                        color: active ? card.accent : soundOption.hovered ? Colors.withAlpha(card.ink, 0.12) : Colors.withAlpha(card.ink, 0.06)
                        border.width: active ? 0 : 1
                        border.color: Colors.withAlpha(card.ink, 0.12)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.setEngine({ volume: soundOption.modelData })

                        StyledText {
                            id: soundText
                            anchors.centerIn: parent
                            text: soundOption.modelData === 0 ? "Off" : soundOption.modelData + "%"
                            font.pixelSize: 12 * card.u
                            font.weight: Font.DemiBold
                            color: soundOption.active ? card.accentInk : card.ink
                        }
                    }
                }
            }

            Flow {
                width: parent.width
                spacing: 6 * card.u

                StyledText {
                    width: 70 * card.u
                    height: 28 * card.u
                    verticalAlignment: Text.AlignVCenter
                    text: "Scaling"
                    font.pixelSize: 12 * card.u
                    color: card.ink
                }

                Repeater {
                    model: [{ mode: "stretch", label: "Stretch" }, { mode: "fill", label: "Fill" }]

                    ClickableRect {
                        id: scalingOption

                        required property var modelData
                        readonly property bool active: WorkshopWallpapers.scaling === modelData.mode

                        width: scalingText.implicitWidth + 22 * card.u
                        height: 28 * card.u
                        radius: DesktopTheme.rad(14) * card.u
                        color: active ? card.accent : scalingOption.hovered ? Colors.withAlpha(card.ink, 0.12) : Colors.withAlpha(card.ink, 0.06)
                        border.width: active ? 0 : 1
                        border.color: Colors.withAlpha(card.ink, 0.12)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WorkshopWallpapers.setScaling(scalingOption.modelData.mode)

                        StyledText {
                            id: scalingText
                            anchors.centerIn: parent
                            text: scalingOption.modelData.label
                            font.pixelSize: 12 * card.u
                            font.weight: Font.DemiBold
                            color: scalingOption.active ? card.accentInk : card.ink
                        }
                    }
                }
            }

            Note {
                text: "Stretch shows all of a wallpaper made for another screen shape, as Wallpaper Engine does on Windows; Fill keeps its proportions and cuts the edges. It pauses while every screen is covered by windows, as videos do. Sound mutes itself while other apps play."
            }

            Item {
                width: 1
                height: 8 * card.u
            }
        }

        // ── Everything else ──
        Column {
            width: parent.width
            spacing: 8 * card.u
            visible: !card.engineMode

            Label {
                text: "WALLPAPER FOLDER"
            }

            Field {
                id: folderField
                placeholderText: "~/Pictures/wallpapers"
                onAccepted: card.applyFolder()
                onTextEdited: card.folderStatus = ""
                KeyNavigation.tab: commandField
            }

            Note {
                text: card.folderStatus === "checking" ? "Looking for it…"
                    : card.folderStatus === "missing" ? "There's no folder there yet."
                    : card.folderStatus === "failed" ? "Couldn't create that folder."
                    : card.folderStatus === "relative" ? "Use a full path, or one starting with ~/"
                    : card.folderEdited ? "Enter to use this folder"
                    : (card.wallpaperCount === 1 ? "1 wallpaper" : card.wallpaperCount + " wallpapers") + " here. Wallhaven downloads are saved here too."
                color: card.folderStatus === "missing" || card.folderStatus === "failed" || card.folderStatus === "relative" ? Colors.error : card.muted
            }

            Chip {
                visible: card.folderStatus === "missing"
                label: "Create it and use it"
                onClicked: card.createFolder()
            }

            Item {
                width: 1
                height: 8 * card.u
            }

            Label {
                text: "WALLPAPER COMMAND"
            }

            Field {
                id: commandField
                placeholderText: "Empty: Quickshell draws the wallpaper"
                font.family: "monospace"
                onAccepted: card.applyCommand()
                onTextEdited: card.commandStatus = ""
                KeyNavigation.tab: keyField
            }

            Note {
                text: card.commandStatus === "running" ? "Trying it on the wallpaper on screen…"
                    : card.commandStatus === "ok" ? "It worked on the wallpaper on screen."
                    : card.commandStatus === "failed" ? "It failed: " + card.commandMessage
                    : card.commandEdited ? (commandField.text.trim() ? "Enter to use this command" : "Enter to let Quickshell draw the wallpaper again")
                    : SettingsConfig.wallpaperCommand ? "Setting a wallpaper runs this, with {} as the file."
                    : "To use your own wallpaper tool, e.g. swww img {} ({} is the file). Empty, Quickshell draws it, with transitions and videos."
                color: card.commandStatus === "failed" ? Colors.error : card.commandStatus === "ok" ? card.accent : card.muted
            }

            Item {
                width: 1
                height: 8 * card.u
            }

            Label {
                text: "WALLHAVEN API KEY"
            }

            Item {
                width: parent.width
                height: keyField.height

                Field {
                    id: keyField
                    width: parent.width - eye.width - 8 * card.u
                    placeholderText: "Optional"
                    echoMode: card.showKey ? TextInput.Normal : TextInput.Password
                    passwordCharacter: "•"
                    onAccepted: card.applyKey()
                    onTextEdited: card.keyStatus = ""
                    KeyNavigation.tab: folderField
                }

                ClickableRect {
                    id: eye
                    anchors.right: parent.right
                    width: 40 * card.u
                    height: 40 * card.u
                    radius: DesktopTheme.rad(12) * card.u
                    color: eye.hovered ? Colors.withAlpha(card.ink, 0.12) : Colors.withAlpha(card.ink, 0.06)
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.showKey = !card.showKey

                    Glyph {
                        anchors.centerIn: parent
                        text: card.showKey ? "visibility_off" : "visibility"
                        font.pixelSize: 18 * card.u
                        color: card.ink
                    }
                }
            }

            Note {
                text: card.keyStatus === "checking" ? "Asking Wallhaven…"
                    : card.keyStatus === "ok" ? "Wallhaven knows this key: NSFW results are available."
                    : card.keyStatus === "rejected" ? "Wallhaven doesn't accept this key."
                    : card.keyStatus === "unreachable" ? "Saved, but Wallhaven couldn't be reached to check it."
                    : card.keyEdited ? (keyField.text.trim() ? "Enter to save the key" : "Enter to remove the key")
                    : "Optional. It unlocks NSFW results and your account's filters; find it at wallhaven.cc/settings/account"
                color: card.keyStatus === "ok" ? card.accent : card.keyStatus === "rejected" ? Colors.error : card.muted
            }

            Item {
                width: 1
                height: 8 * card.u
            }
        }

        Label {
            text: "LOOK"
        }

        PickerOptions {
            width: parent.width
            u: card.u
            ink: card.ink
            muted: card.muted
            accent: card.accent
            accentInk: card.accentInk
            options: [
                { key: "deck", label: "Deck of swatches", icon: "style" },
                { key: "fan", label: "Fan from a hub", icon: "pie_chart" },
                { key: "carousel", label: "Carousel", icon: "view_carousel" }
            ]
            value: ["fan", "carousel"].indexOf(SettingsConfig.wallpaperPickerDesign) >= 0 ? SettingsConfig.wallpaperPickerDesign : "deck"
            onPicked: key => card.designPicked(key)
        }

        Note {
            text: SettingsConfig.wallpaperPickerDesign === "fan"
                ? "Blades of whole wallpapers open from a dial you can drag along the screen's edge; the one in front is widest. D switches."
                : SettingsConfig.wallpaperPickerDesign === "carousel"
                ? "Whole wallpapers on a ring in 3D, the one in front flat in the middle. D switches."
                : "Paint-chip cards dressed in each wallpaper's colours, held as a hand. D switches."
        }

        Item {
            width: 1
            height: 8 * card.u
        }

        Label {
            text: "SETTING A WALLPAPER"
        }

        PickerOptions {
            width: parent.width
            u: card.u
            ink: card.ink
            muted: card.muted
            accent: card.accent
            accentInk: card.accentInk
            options: [
                { key: "grow", label: "Grow in", icon: "open_in_full" },
                { key: "transition", label: "Transition", icon: "animation" },
                { key: "stay", label: "Stay open", icon: "push_pin" }
            ]
            value: SettingsConfig.wallpaperChoice
            onPicked: key => SettingsConfig.wallpaperSetStyle = key
        }

        Note {
            text: SettingsConfig.wallpaperChoice === "transition"
                ? "The picker closes first, then the wallpaper changes with the desktop theme's transition, in plain view."
                : SettingsConfig.wallpaperChoice === "stay"
                ? "The wallpaper changes straight away under the picker, which stays open for more browsing."
                : "The chosen one grows into the wallpaper, then the picker closes."
        }
    }
}
