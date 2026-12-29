import QtQuick
import qs.components
import qs.services as Services
import qs.aikira
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.colors
import qs.aikira.components

Item {
    id: root
    implicitWidth:  AppState.panelWidth
    implicitHeight: AppState.panelHeight

    // Where the panel (its Loader) moves about: the whole screen.
    readonly property Item area: parent ? parent.parent : null
    readonly property real maxX: area ? Math.max(0, area.width - width) : 0
    readonly property real maxY: area ? Math.max(0, area.height - height) : 0

    // Brings a moved panel back in when the screen has become smaller. Called
    // late, once the centring in shell.qml has followed the change, and only
    // writes what's out of bounds: a write ends that centring.
    function keepOnScreen() {
        const win = root.parent
        if (!win || !area) return
        const x = Math.max(0, Math.min(maxX, win.x))
        const y = Math.max(0, Math.min(maxY, win.y))
        if (area.width >= width && win.x !== x) win.x = x
        if (area.height >= height && win.y !== y) win.y = y
        // Larger than the screen: its top left corner stays in reach.
        if (area.width < width && win.x > 0) win.x = 0
        if (area.height < height && win.y > 0) win.y = 0
    }

    Connections {
        target: root.area
        function onWidthChanged() { Qt.callLater(root.keepOnScreen) }
        function onHeightChanged() { Qt.callLater(root.keepOnScreen) }
    }

    Component.onCompleted: {
        // The screen may have changed while the panel was closed.
        Qt.callLater(root.keepOnScreen)
        AppState.bootstrap()
        // Reload active conversation messages each time the panel is opened.
        // This covers the case where the Loader destroys and recreates the component
        // (aikiraLoader.active = false → true) while AppState's singleton persists.
        if (AppState.activeConversation && !AppState.streaming) {
            Api.loadMessages(AppState.activeConversation.id, function(err, data) {
                if (!err) AppState.messages = data
            })
        }
    }

    // The stream process dies with the panel, so a reply cut off by closing it
    // would otherwise leave AppState streaming and the input disabled for good.
    Component.onDestruction: {
        AppState.streaming = false
        AppState.streamBuffer = ""
    }

    Connections {
        target: AppState
        function onErrorOccurred(msg) { errorToast.show(msg) }
    }

    // ── SSE streaming process ──────────────────────────────────────────────
    Process {
        id: streamProc
        running: false

        stdout: SplitParser {
            onRead: function(line) {
                if (!line || !line.trim()) return
                let evt
                try { evt = JSON.parse(line) } catch(e) { return }

                if (evt.type === "token") {
                    // Only update streamBuffer — the streaming bubble binds to it directly,
                    // so no messages array replacement is needed and the ListView stays stable.
                    AppState.streamBuffer = AppState.streamBuffer + evt.content

                } else if (evt.type === "done") {
                    const msgs = AppState.messages ? AppState.messages.slice() : []
                    for (let i = msgs.length - 1; i >= 0; i--) {
                        if (msgs[i] && msgs[i].id === "streaming") {
                            msgs[i] = { id: evt.message_id, role: "assistant",
                                content: AppState.streamBuffer,
                                created_at: new Date().toISOString() }
                            break
                        }
                    }
                    AppState.messages = msgs
                    // Append completed response to alternatives list when rerolling
                    if (AppState.lastAiAlternatives.length > 0) {
                        const alts = AppState.lastAiAlternatives.concat([AppState.streamBuffer])
                        AppState.lastAiAlternatives = alts
                        AppState.lastAiAltIndex = alts.length - 1
                    }
                    AppState.streamBuffer = ""
                    AppState.streaming    = false
                    streamProc.running    = false

                } else if (evt.type === "error") {
                    AppState.errorOccurred(evt.detail)
                    AppState.streaming    = false
                    AppState.streamBuffer = ""
                    streamProc.running    = false
                }
            }
        }
    }

    function sendMessage(text) {
        if (!AppState.activeConversation || AppState.streaming) return
        if (!text || !text.trim()) return

        // Sending a new message locks in the current response — clear alternatives
        AppState.lastAiAlternatives = []
        AppState.lastAiAltIndex = 0

        const msgs = AppState.messages ? AppState.messages.slice() : []
        msgs.push({ id: "user_" + Date.now(), role: "user",
            content: text, created_at: new Date().toISOString() })
        msgs.push({ id: "streaming", role: "assistant",
            content: "", created_at: new Date().toISOString() })
        AppState.messages     = msgs
        AppState.streamBuffer = ""
        AppState.streaming    = true

        streamProc.command = [
            "python3",
            Quickshell.env("HOME") + "/.config/quickshell/scripts/aikira/aikira-stream.py",
            AppState.activeConversation.id,
            text
        ]
        streamProc.running = true
    }

    function rerollMessage() {
        if (!AppState.activeConversation || AppState.streaming) return

        // On the very first reroll, capture the original response as alternatives[0]
        if (AppState.lastAiAlternatives.length === 0) {
            const cur = AppState.messages || []
            for (let i = cur.length - 1; i >= 0; i--) {
                if (cur[i] && cur[i].role === "assistant" && cur[i].id !== "streaming") {
                    AppState.lastAiAlternatives = [cur[i].content]
                    AppState.lastAiAltIndex = 0
                    break
                }
            }
        }

        const msgs = AppState.messages ? AppState.messages.slice() : []
        for (let i = msgs.length - 1; i >= 0; i--) {
            if (msgs[i] && msgs[i].role === "assistant" && msgs[i].id !== "streaming") {
                msgs.splice(i, 1)
                break
            }
        }
        msgs.push({ id: "streaming", role: "assistant",
            content: "", created_at: new Date().toISOString() })
        AppState.messages     = msgs
        AppState.streamBuffer = ""
        AppState.streaming    = true

        streamProc.command = [
            "python3",
            Quickshell.env("HOME") + "/.config/quickshell/scripts/aikira/aikira-stream.py",
            AppState.activeConversation.id,
            "--reroll"
        ]
        streamProc.running = true
    }

    Rectangle {
        anchors.fill: parent
        color: Colors.background
        radius: Services.DesktopTheme.rad(12)

        PanelDecor {
            radius: Services.DesktopTheme.rad(12)
            title: "aikira"
        }
    }

    // Drag the panel by its top edge.
    MouseArea {
        width: parent.width
        height: 25
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        drag.target: root.parent
        drag.axis: Drag.XAndYAxis
        drag.minimumX: 0
        drag.minimumY: 0
        drag.maximumX: root.maxX
        drag.maximumY: root.maxY
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Sidebar {
            Layout.preferredWidth: 260
            Layout.fillHeight: true
            onCloseRequested: root.visible = false
        }

        Rectangle {
            width: 1
            Layout.fillHeight: true
            color: Colors.outline_variant
            opacity: 0.5
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ChatPanel {
                anchors.fill: parent
                visible: AppState.view === "chat"
                onSendMessage: function(text) { root.sendMessage(text) }
                onRerollMessage: root.rerollMessage()
            }

            CharacterEditor {
                anchors.fill: parent
                visible: AppState.view === "character_editor"
            }

            ProxyManager {
                anchors.fill: parent
                visible: AppState.view === "proxy_manager"
            }

            PersonaSelector {
                anchors.fill: parent
                visible: AppState.view === "persona_selector"
            }

            CharacterBrowser {
                anchors.fill: parent
                visible: AppState.view === "character_browser"
            }
        }
    }

    // Edge and corner resize handles (all 8 directions).
    Repeater {
        model: [
            { edge: "l",  left: true,  right: false, top: false, bottom: false, cursor: Qt.SizeHorCursor },
            { edge: "r",  left: false, right: true,  top: false, bottom: false, cursor: Qt.SizeHorCursor },
            { edge: "t",  left: false, right: false, top: true,  bottom: false, cursor: Qt.SizeVerCursor },
            { edge: "b",  left: false, right: false, top: false, bottom: true,  cursor: Qt.SizeVerCursor },
            { edge: "tl", left: true,  right: false, top: true,  bottom: false, cursor: Qt.SizeFDiagCursor },
            { edge: "br", left: false, right: true,  top: false, bottom: true,  cursor: Qt.SizeFDiagCursor },
            { edge: "tr", left: false, right: true,  top: true,  bottom: false, cursor: Qt.SizeBDiagCursor },
            { edge: "bl", left: true,  right: false, top: false, bottom: true,  cursor: Qt.SizeBDiagCursor }
        ]

        MouseArea {
            id: handle
            required property var modelData

            readonly property int edgeThickness: 6
            readonly property int cornerSize:    14
            readonly property real minWidth:     640
            readonly property real minHeight:    420
            readonly property bool isCorner:     (modelData.left || modelData.right) && (modelData.top || modelData.bottom)

            property real grabX: 0
            property real grabY: 0
            property real startX: 0
            property real startY: 0
            property real startW: 0
            property real startH: 0

            x: modelData.right ? root.width - width : (modelData.left ? 0 : cornerSize)
            y: modelData.bottom ? root.height - height : (modelData.top ? 0 : cornerSize)
            width: isCorner ? cornerSize
                 : (modelData.left || modelData.right) ? edgeThickness
                 : root.width - cornerSize * 2
            height: isCorner ? cornerSize
                  : (modelData.top || modelData.bottom) ? edgeThickness
                  : root.height - cornerSize * 2

            z: isCorner ? 12 : 11
            hoverEnabled: true
            cursorShape: modelData.cursor

            onPressed: function(mouse) {
                const win = root.parent
                if (!win || !win.parent) return
                const p = handle.mapToItem(win.parent, mouse.x, mouse.y)
                grabX  = p.x
                grabY  = p.y
                startX = win.x
                startY = win.y
                startW = AppState.panelWidth
                startH = AppState.panelHeight
                // Pin current position so the opposite edge stays fixed while resizing.
                win.x = startX
                win.y = startY
            }

            onPositionChanged: function(mouse) {
                if (!pressed) return
                const win = root.parent
                if (!win || !win.parent) return
                const p  = handle.mapToItem(win.parent, mouse.x, mouse.y)
                const dx = p.x - grabX
                const dy = p.y - grabY
                const maxW = win.parent.width
                const maxH = win.parent.height

                if (modelData.right) {
                    AppState.panelWidth = Math.max(minWidth, Math.min(maxW - startX, Math.round(startW + dx)))
                } else if (modelData.left) {
                    const newW = Math.max(minWidth, Math.min(startX + startW, Math.round(startW - dx)))
                    AppState.panelWidth = newW
                    win.x = startX + (startW - newW)
                }

                if (modelData.bottom) {
                    AppState.panelHeight = Math.max(minHeight, Math.min(maxH - startY, Math.round(startH + dy)))
                } else if (modelData.top) {
                    const newH = Math.max(minHeight, Math.min(startY + startH, Math.round(startH - dy)))
                    AppState.panelHeight = newH
                    win.y = startY + (startH - newH)
                }
            }
        }
    }

    ErrorToast {
        id: errorToast
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: 24
        }
    }
}
