pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.colors
import qs.components
import qs.services as Services
import qs.settings

// The avatar picker: a wheel turning out of the bottom-right corner. Your
// pictures ride its rim, rolling in and out past the screen's edges; the one
// on the diagonal is shown big by the corner. Scroll, drag the wheel or use
// the arrow keys to turn it; click the one in focus (or the big one, or press
// Enter) to use it.
//
// The folder button on the rim turns it into a folder wheel: subfolders ride
// the rim (click one to go in, the arrow to go up, "/" to type a path) and
// the big one shows what the folder holds; click it to use that folder. The
// picker lists it from then on (SettingsConfig.avatarDir; nothing is copied).
Item {
    id: root

    property bool opened: false
    // "avatars" or "folders".
    property string mode: "avatars"
    readonly property bool browsing: mode === "folders"

    // 0 closed .. 1 open; the wheel grows and turns in from the corner.
    property real progress: opened ? 1 : 0
    Behavior on progress {
        NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
    }

    // The wheel's radius on screen (only a quarter of it shows).
    readonly property real wheelR: 460
    readonly property real orbitR: 350
    readonly property real orbSize: 62
    readonly property real hubSize: 150
    // The hub's centre: this far from the corner along the diagonal.
    readonly property real hubDist: 178
    readonly property real focusDeg: 225
    readonly property real stepDeg: 17

    anchors.right: parent.right
    anchors.bottom: parent.bottom
    implicitWidth: progress > 0 ? wheelR : 0
    implicitHeight: progress > 0 ? wheelR : 0
    visible: progress > 0
    clip: true

    // A point on the wheel, from its centre (the corner), in degrees
    // (180 = left along the bottom edge, 270 = up the right edge).
    function px(r, deg) { return wheelR + r * Math.cos(deg * Math.PI / 180) }
    function py(r, deg) { return wheelR + r * Math.sin(deg * Math.PI / 180) }

    // ── Folders ───────────────────────────────────────────────────────────

    readonly property string home: Quickshell.env("HOME")
    function expand(p) {
        p = (p || "").trim().replace(/\/+$/, "")
        if (p === "~") return home
        if (p.startsWith("~/")) return home + p.slice(1)
        return p
    }
    function tilde(p) {
        if (p === home) return "~"
        return p.startsWith(home + "/") ? "~" + p.slice(home.length) : p
    }
    readonly property string folderPath: expand(SettingsConfig.avatarDir || "~/Pictures/avatars")
    // The folder being looked at while browsing.
    property string browsePath: home

    readonly property var picFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.gif"]

    FolderListModel {
        id: avatarModel
        folder: "file://" + root.folderPath
        nameFilters: root.picFilters
        showDirs: false
        sortField: FolderListModel.Name
        onCountChanged: root.syncCurrent()
    }
    FolderListModel {
        id: dirModel
        folder: "file://" + root.browsePath
        showFiles: false
        showDirs: true
        showDotAndDotDot: false
        showHidden: false
        sortField: FolderListModel.Name
    }
    FolderListModel {
        id: browsePics
        folder: "file://" + root.browsePath
        nameFilters: root.picFilters
        showDirs: false
        sortField: FolderListModel.Name
    }

    readonly property var model: browsing ? dirModel : avatarModel
    readonly property int count: model.count

    // ── Turning ───────────────────────────────────────────────────────────

    // Continuous position (items from the first); `pos` follows it.
    property real target: 0
    property bool dragging: false
    property real pos: target
    Behavior on pos {
        enabled: !root.dragging
        NumberAnimation { duration: 440; easing.type: Easing.OutCubic }
    }
    // Where the avatar wheel was while browsing folders.
    property real savedTarget: 0

    function mod(a, n) { return ((a % n) + n) % n }
    // An offset from the focus, wrapped to the near side.
    function wrapRel(d) {
        if (count <= 0) return 0
        let r = mod(d, count)
        if (r > count / 2) r -= count
        return r
    }
    readonly property int focusIdx: count > 0 ? mod(Math.round(target), count) : -1
    readonly property string focusPath: (model.count, model.folder,
        focusIdx >= 0 ? (model.get(focusIdx, "filePath") || "") : "")

    function step(d) {
        if (count <= 0) return
        target = Math.round(target) + d
    }
    function focusOn(i) {
        if (count <= 0 || i < 0) return
        target = Math.round(target) + wrapRel(i - Math.round(target))
    }
    // Move without turning (a new wheel's worth of items).
    function jumpTo(t) {
        dragging = true
        target = t
        dragging = false
    }

    // ── Current avatar ────────────────────────────────────────────────────

    property string currentPath: ""
    readonly property int currentIdx: {
        const n = avatarModel.count
        for (let i = 0; i < n; i++)
            if (avatarModel.get(i, "filePath") === currentPath) return i
        return -1
    }
    // Turn to the current one once both it and the folder are known.
    property bool pendingSync: false
    function syncCurrent() {
        if (!pendingSync || browsing || avatarModel.count === 0 || currentPath === "") return
        pendingSync = false
        if (currentIdx >= 0) focusOn(currentIdx)
    }

    Process {
        id: readLink
        command: ["readlink", root.home + "/.cache/current_avatar"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.currentPath = text.trim()
                root.syncCurrent()
            }
        }
    }

    Process { id: linkProc }

    property bool applying: false
    function applyFocused() {
        if (browsing || focusIdx < 0 || !focusPath || applying) return
        linkProc.exec(["ln", "-sfn", focusPath, home + "/.cache/current_avatar"])
        currentPath = focusPath
        applying = true
        applyPulse.restart()
        closeTimer.restart()
    }
    Timer {
        id: closeTimer
        interval: 520
        onTriggered: { root.applying = false; root.close() }
    }

    // ── Browsing ──────────────────────────────────────────────────────────

    property string pathError: ""

    function openBrowser() {
        if (browsing) return
        savedTarget = Math.round(target)
        browsePath = folderPath
        pathError = ""
        mode = "folders"
        jumpTo(0)
    }
    function closeBrowser() {
        if (!browsing) return
        pathEditing = false
        mode = "avatars"
        jumpTo(savedTarget)
        root.forceActiveFocus()
    }
    function browseTo(p) {
        pathError = ""
        browsePath = p.length > 1 ? p.replace(/\/+$/, "") : p
        jumpTo(0)
    }
    function browseUp() {
        if (browsePath === "/") return
        const i = browsePath.lastIndexOf("/")
        browseTo(i <= 0 ? "/" : browsePath.slice(0, i))
    }
    function enterFocused() {
        if (browsing && focusPath) browseTo(focusPath)
    }
    function useBrowsed() {
        if (!browsing || browsePics.count === 0) return
        const t = tilde(browsePath)
        SettingsConfig.avatarDir = t === "~" ? "~/" : t
        savedTarget = 0
        pendingSync = true
        closeBrowser()
        syncCurrent()
    }

    // A typed path.
    property bool pathEditing: false
    property string pendingPath: ""
    Process {
        id: dirCheck
        onExited: code => {
            if (code === 0) {
                root.pathEditing = false
                root.browseTo(root.pendingPath)
                root.forceActiveFocus()
            } else {
                root.pathError = "No such folder"
            }
        }
    }
    function editPath() {
        if (!browsing) return
        pathField.text = tilde(browsePath)
        pathError = ""
        pathEditing = true
        pathField.forceActiveFocus()
        pathField.selectAll()
    }
    function submitPath() {
        const p = expand(pathField.text)
        if (!p.startsWith("/")) { pathError = "Use a full path or ~/"; return }
        pendingPath = p
        dirCheck.exec(["test", "-d", p])
    }

    // ── The wheel ─────────────────────────────────────────────────────────

    Item {
        id: wheel
        width: root.wheelR
        height: root.wheelR
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        opacity: Math.min(1, root.progress * 1.6)
        transform: [
            Scale {
                origin.x: wheel.width
                origin.y: wheel.height
                xScale: 0.55 + 0.45 * root.progress
                yScale: 0.55 + 0.45 * root.progress
            },
            Rotation {
                origin.x: wheel.width
                origin.y: wheel.height
                angle: (1 - root.progress) * 28
            }
        ]

        // The disc, its middle at the corner.
        Rectangle {
            width: root.wheelR * 2
            height: width
            radius: width / 2
            x: root.wheelR - width / 2
            y: root.wheelR - height / 2
            color: Colors.withAlpha(Colors.surface_container, 0.94)
            border.width: 1
            border.color: Colors.withAlpha(Colors.outline_variant, 0.6)
        }
        // A lit rim just inside its edge.
        Rectangle {
            width: (root.wheelR - 5) * 2
            height: width
            radius: width / 2
            x: root.wheelR - width / 2
            y: root.wheelR - height / 2
            color: "transparent"
            border.width: 1
            border.color: Colors.withAlpha(Services.DesktopTheme.accent, 0.35)
        }

        // Ticks round the rim, turning with the wheel.
        Repeater {
            model: 40
            delegate: Rectangle {
                required property int index
                readonly property real deg: 168 + root.mod(index * 3 - root.pos * root.stepDeg * 0.5, 120)
                readonly property bool major: index % 5 === 0
                readonly property real r: root.wheelR - 18 - width / 2
                width: major ? 12 : 6
                height: 1.5
                antialiasing: true
                color: major ? Colors.withAlpha(Services.DesktopTheme.accent, 0.6)
                             : Colors.withAlpha(Colors.outline_variant, 0.6)
                x: root.px(r, deg) - width / 2
                y: root.py(r, deg) - height / 2
                rotation: deg
            }
        }

        // The orbit's track, and a dashed ring geared to it.
        Rectangle {
            width: root.orbitR * 2
            height: width
            radius: width / 2
            x: root.wheelR - width / 2
            y: root.wheelR - height / 2
            color: "transparent"
            border.width: 1
            border.color: Colors.withAlpha(Colors.outline_variant, 0.4)
        }
        Shape {
            id: dashRing
            readonly property real r: root.hubDist + root.hubSize / 2 + 26
            width: r * 2
            height: r * 2
            x: root.wheelR - r
            y: root.wheelR - r
            preferredRendererType: Shape.CurveRenderer
            rotation: -root.pos * root.stepDeg * 0.7
            ShapePath {
                strokeColor: Colors.withAlpha(Colors.primary, 0.25)
                strokeWidth: 1.5
                fillColor: "transparent"
                strokeStyle: ShapePath.DashLine
                dashPattern: [2, 6]
                PathAngleArc {
                    centerX: dashRing.r
                    centerY: dashRing.r
                    radiusX: dashRing.r - 1
                    radiusY: dashRing.r - 1
                    startAngle: 0
                    sweepAngle: 360
                }
            }
        }

        // Turn it by dragging anywhere on the disc, or scrolling.
        MouseArea {
            id: spinArea
            anchors.fill: parent
            // Only the disc takes the mouse, not the rest of the corner.
            function onDisc(mx, my) {
                const dx = mx - root.wheelR, dy = my - root.wheelR
                return dx * dx + dy * dy <= root.wheelR * root.wheelR
            }
            property real startAngle: 0
            property real startTarget: 0
            property real wheelAcc: 0

            function angleAt(mx, my) {
                return Math.atan2(my - root.wheelR, mx - root.wheelR) * 180 / Math.PI
            }
            onPressed: mouse => {
                if (!onDisc(mouse.x, mouse.y)) { mouse.accepted = false; return }
                startAngle = angleAt(mouse.x, mouse.y)
                startTarget = root.target
                root.dragging = true
            }
            onPositionChanged: mouse => {
                if (!pressed) return
                let d = angleAt(mouse.x, mouse.y) - startAngle
                while (d > 180) { d -= 360; startAngle += 360 }
                while (d < -180) { d += 360; startAngle -= 360 }
                root.target = startTarget - d / root.stepDeg
            }
            onReleased: { root.dragging = false; root.target = Math.round(root.target) }
            onCanceled: { root.dragging = false; root.target = Math.round(root.target) }
            onWheel: wheel => {
                if (!onDisc(wheel.x, wheel.y)) { wheel.accepted = false; return }
                const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : -wheel.angleDelta.x
                wheelAcc += d
                while (wheelAcc >= 120) { root.step(-1); wheelAcc -= 120 }
                while (wheelAcc <= -120) { root.step(1); wheelAcc += 120 }
            }
        }

        // The lens on the diagonal: items turn through it.
        Rectangle {
            id: lens
            readonly property real s: root.orbSize * 1.32 + 12
            visible: root.count > 0
            width: s
            height: s
            radius: s / 2
            x: root.px(root.orbitR, root.focusDeg) - s / 2
            y: root.py(root.orbitR, root.focusDeg) - s / 2
            color: "transparent"
            border.width: 2
            border.color: Colors.primary
            z: 50
        }
        // Its pointer, aimed at the hub.
        Shape {
            visible: root.count > 0
            readonly property real r: root.orbitR - lens.s / 2 - 14
            width: 12
            height: 8
            x: root.px(r, root.focusDeg) - 6
            y: root.py(r, root.focusDeg) - 4
            rotation: root.focusDeg + 90
            z: 50
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: Colors.primary
                strokeColor: "transparent"
                startX: 0; startY: 0
                PathLine { x: 12; y: 0 }
                PathLine { x: 6; y: 8 }
                PathLine { x: 0; y: 0 }
            }
        }

        // The items on the rim: pictures, or folders while browsing.
        Repeater {
            model: root.model
            delegate: Item {
                id: sat
                required property string filePath
                required property string fileName
                required property int index

                readonly property real rel: root.wrapRel(index - root.pos)
                readonly property real dist: Math.abs(rel)
                readonly property real near: Math.max(0, 1 - dist)
                readonly property real deg: root.focusDeg + rel * root.stepDeg
                readonly property bool isCurrent: !root.browsing && filePath === root.currentPath
                property bool hov: satMa.containsMouse

                width: root.orbSize
                height: root.orbSize
                x: root.px(root.orbitR, deg) - width / 2
                y: root.py(root.orbitR, deg) - height / 2
                z: 40 - dist
                // Past the screen's edges (and a bit) there's nothing to draw.
                visible: deg > 150 && deg < 300
                scale: (0.9 + 0.42 * near) * (hov ? 1.07 : 1)
                opacity: 0.55 + 0.45 * near
                Behavior on scale { enabled: !root.dragging; NumberAnimation { duration: 140 } }

                // Halo when hovered.
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width + 8
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 1.5
                    border.color: Colors.withAlpha(Colors.primary, 0.5)
                    opacity: sat.hov && sat.near < 0.5 ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                }

                AvatarOrb {
                    anchors.fill: parent
                    visible: !root.browsing
                    pixelSize: 168
                    source: root.browsing ? "" : "file://" + sat.filePath
                }

                // A folder: a disc with its icon, the name under it.
                Rectangle {
                    anchors.fill: parent
                    visible: root.browsing
                    radius: width / 2
                    color: Colors.surface_container_high
                    border.width: 1
                    border.color: Colors.withAlpha(Colors.outline_variant, 0.6)
                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "󰉋"
                        font.pixelSize: 26
                        color: Colors.primary
                    }
                }
                StyledText {
                    visible: root.browsing
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom
                    anchors.topMargin: 4
                    width: Math.min(implicitWidth, 86)
                    horizontalAlignment: Text.AlignHCenter
                    text: sat.fileName
                    elide: Text.ElideRight
                    font.pixelSize: 10
                    color: Colors.on_surface
                    opacity: sat.near > 0.5 || sat.hov ? 1 : 0.7
                }

                // The one in use: a dot on the outside of the rim.
                Rectangle {
                    visible: sat.isCurrent
                    width: 9
                    height: 9
                    radius: 4.5
                    color: Colors.primary
                    border.width: 2
                    border.color: Colors.surface_container
                    x: sat.width / 2 + (sat.width / 2 + 2) * Math.cos(sat.deg * Math.PI / 180) - width / 2
                    y: sat.height / 2 + (sat.height / 2 + 2) * Math.sin(sat.deg * Math.PI / 180) - height / 2
                }

                MouseArea {
                    id: satMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (sat.index !== root.focusIdx || sat.near < 0.9)
                            root.focusOn(sat.index)
                        else if (root.browsing)
                            root.enterFocused()
                        else
                            root.applyFocused()
                    }
                    onWheel: wheel => spinArea.wheel(wheel)
                }
            }
        }

        // Nothing on the rim.
        StyledText {
            visible: root.count === 0
            x: root.px(root.orbitR, root.focusDeg) - width / 2
            y: root.py(root.orbitR, root.focusDeg) - height / 2
            rotation: root.focusDeg + 90
            text: root.browsing ? "no folders inside" : "no pictures here"
            font.pixelSize: 12
            color: Colors.on_surface_variant
        }

        // ── Hub: the item in focus, big ───────────────────────────────────
        Item {
            id: hub
            width: root.hubSize
            height: root.hubSize
            x: root.px(root.hubDist, root.focusDeg) - width / 2
            y: root.py(root.hubDist, root.focusDeg) - height / 2 - 8
            z: 30

            // Avatars: the focused picture. Folders: the browsed folder's
            // first picture (what you'd get).
            readonly property string want: root.browsing
                ? (browsePics.count, browsePics.folder,
                   browsePics.count > 0 ? "file://" + browsePics.get(0, "filePath") : "")
                : (root.focusPath ? "file://" + root.focusPath : "")
            property string shown: ""
            onWantChanged: swap()
            Component.onCompleted: swap()
            // Cross-fade: the old picture stays under the new one until
            // it's loaded and faded in.
            function swap() {
                if (want === shown) return
                shown = want
                if (want === "") {
                    hubBack.source = ""
                    hubFront.source = ""
                    return
                }
                hubBack.source = hubFront.source
                hubFront.opacity = 0
                hubFront.source = want
                if (hubFront.ready) fadeIn.restart()
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width + 12
                height: width
                radius: width / 2
                color: Colors.surface_container
                border.width: 2
                border.color: !root.browsing && root.focusIdx === root.currentIdx && root.focusIdx >= 0
                    ? Colors.primary : Colors.withAlpha(Colors.outline_variant, 0.7)
                Behavior on border.color { ColorAnimation { duration: 200 } }
            }
            Rectangle {
                id: pulse
                anchors.centerIn: parent
                width: parent.width + 12
                height: width
                radius: width / 2
                color: "transparent"
                border.width: 3
                border.color: Colors.primary
                opacity: 0
            }
            ParallelAnimation {
                id: applyPulse
                NumberAnimation { target: pulse; property: "scale"; from: 1; to: 1.5; duration: 480; easing.type: Easing.OutCubic }
                NumberAnimation { target: pulse; property: "opacity"; from: 0.9; to: 0; duration: 480 }
                SequentialAnimation {
                    NumberAnimation { target: hub; property: "scale"; to: 0.94; duration: 110 }
                    NumberAnimation { target: hub; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack }
                }
            }

            AvatarOrb {
                id: hubBack
                anchors.fill: parent
                pixelSize: 300
                visible: source !== ""
            }
            AvatarOrb {
                id: hubFront
                anchors.fill: parent
                pixelSize: 300
                visible: source !== ""
                onReadyChanged: if (ready) fadeIn.restart()
            }
            NumberAnimation { id: fadeIn; target: hubFront; property: "opacity"; to: 1; duration: 200 }

            // An empty folder, or none to show.
            MaterialIcon {
                anchors.centerIn: parent
                visible: hub.want === ""
                text: root.browsing ? "󰉖" : "󰀄"
                font.pixelSize: 54
                color: Colors.on_surface_variant
            }

            // Browsing: a veil saying what clicking does.
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                visible: root.browsing && browsePics.count > 0
                color: Qt.rgba(0, 0, 0, hubMa.containsMouse ? 0.55 : 0.4)
                Behavior on color { ColorAnimation { duration: 140 } }
                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    MaterialIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "󰄬"
                        font.pixelSize: 28
                        color: "white"
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Use this folder"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: "white"
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: browsePics.count === 1 ? "1 picture" : browsePics.count + " pictures"
                        font.pixelSize: 10
                        color: Qt.rgba(1, 1, 1, 0.8)
                    }
                }
            }

            MouseArea {
                id: hubMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.browsing ? root.useBrowsed() : root.applyFocused()
                onWheel: wheel => spinArea.wheel(wheel)
            }
        }

        // Under the hub: the name and where it is, or the folder's path.
        Column {
            id: caption
            anchors.horizontalCenter: hub.horizontalCenter
            y: hub.y + hub.height + 12
            spacing: 1
            z: 30
            visible: !root.pathEditing
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, 200)
                horizontalAlignment: Text.AlignHCenter
                text: root.browsing ? root.tilde(root.browsePath)
                    : root.focusPath ? root.focusPath.slice(root.focusPath.lastIndexOf("/") + 1).replace(/\.[^.]+$/, "")
                    : root.tilde(root.folderPath)
                elide: root.browsing ? Text.ElideLeft : Text.ElideRight
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: Colors.on_surface
                MouseArea {
                    anchors.fill: parent
                    enabled: root.browsing
                    cursorShape: root.browsing ? Qt.IBeamCursor : Qt.ArrowCursor
                    onClicked: root.editPath()
                }
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.browsing
                    ? (browsePics.count === 0 ? "no pictures · / to type a path" : "/ to type a path")
                    : root.count === 0 ? "choose a folder ↗"
                    : root.focusIdx === root.currentIdx
                        ? "in use · " + (root.focusIdx + 1) + " of " + root.count
                        : (root.focusIdx + 1) + " of " + root.count
                font.pixelSize: 10
                color: !root.browsing && root.count > 0 && root.focusIdx === root.currentIdx
                    ? Colors.primary : Colors.on_surface_variant
            }
        }

        // Typing a path (browsing; "/" or a click on the path).
        StyledTextField {
            id: pathField
            visible: root.pathEditing
            z: 60
            width: 230
            height: 32
            x: Math.min(hub.x + hub.width / 2 - width / 2, root.wheelR - width - 12)
            y: hub.y + hub.height + 8
            font.pixelSize: 12
            leftPadding: 10
            radius: Services.DesktopTheme.rad(16)
            selectByMouse: true
            focusBorderColor: Colors.primary
            borderColor: root.pathError !== "" ? Colors.error : Colors.outline_variant
            onAccepted: root.submitPath()
            onTextEdited: root.pathError = ""
            Keys.onEscapePressed: event => {
                root.pathEditing = false
                root.forceActiveFocus()
                event.accepted = true
            }
            StyledText {
                visible: root.pathError !== ""
                anchors.bottom: parent.top
                anchors.bottomMargin: 3
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.pathError
                font.pixelSize: 10
                color: Colors.error
            }
        }

        // ── Buttons on the rim ────────────────────────────────────────────

        // Up the right edge: the folder (avatars) or back (folders).
        AvatarRimButton {
            readonly property real deg: 258
            x: root.px(root.wheelR - 46, deg) - width / 2
            y: root.py(root.wheelR - 46, deg) - height / 2
            z: 70
            icon: root.browsing ? "󰅖" : "󰉋"
            tip: root.browsing ? "back" : root.tilde(root.folderPath)
            onClicked: root.browsing ? root.closeBrowser() : root.openBrowser()
        }
        // Along the bottom: up a folder (folders only).
        AvatarRimButton {
            readonly property real deg: 192
            x: root.px(root.wheelR - 46, deg) - width / 2
            y: root.py(root.wheelR - 46, deg) - height / 2
            z: 70
            labelAbove: true
            visible: root.browsing
            enabled: root.browsePath !== "/"
            icon: "󰁝"
            tip: "up"
            onClicked: root.browseUp()
        }
    }

    // ── Open / close ──────────────────────────────────────────────────────

    function open() {
        mode = "avatars"
        pathEditing = false
        applying = false
        pendingSync = true
        opened = true
        readLink.running = true
        forceActiveFocus()
    }

    function close() {
        opened = false
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            if (browsing) closeBrowser()
            else close()
            event.accepted = true
            return
        }
        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_Down:
        case Qt.Key_H:
        case Qt.Key_J:
            step(-1); event.accepted = true; break
        case Qt.Key_Right:
        case Qt.Key_Up:
        case Qt.Key_L:
        case Qt.Key_K:
        case Qt.Key_Tab:
            step(1); event.accepted = true; break
        case Qt.Key_Home:
            focusOn(0); event.accepted = true; break
        case Qt.Key_End:
            focusOn(count - 1); event.accepted = true; break
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (browsing) {
                if (event.modifiers & Qt.ShiftModifier) useBrowsed()
                else enterFocused()
            } else {
                applyFocused()
            }
            event.accepted = true; break
        case Qt.Key_Space:
            if (browsing) useBrowsed()
            else applyFocused()
            event.accepted = true; break
        case Qt.Key_Backspace:
            if (browsing) browseUp()
            event.accepted = true; break
        case Qt.Key_Slash:
        case Qt.Key_AsciiTilde:
            if (browsing) editPath()
            event.accepted = true; break
        case Qt.Key_O:
            if (!browsing) openBrowser()
            event.accepted = true; break
        }
    }
}

