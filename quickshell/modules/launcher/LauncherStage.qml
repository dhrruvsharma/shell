pragma ComponentBehavior: Bound
import QtQuick
import qs.colors
import qs.modules.control
import qs.services as Services

// What both launchers stand on (LauncherTrie, LauncherCatalogue): the
// darkened desktop, the search (an unseen field; each scene shows what's
// typed its own way), coming in and going out, launching, and the switch
// between the two (Ctrl+Tab, or the names at the top right).
//
// A scene puts its things in here, says what its keys do in `keyHandler`
// (event → true when it took the key) and what the scroll wheel does in
// `wheelHandler`, and lists its keys in `hints`.
Item {
    id: stage

    required property LauncherWindow launcher
    default property alias content: scene.data

    anchors.fill: parent

    // What's typed, and the same once typing has paused for `debounce` ms
    // (what a scene searches with, so fast typing doesn't redo its search
    // and its animations on every key). Keys that act on the results (Enter,
    // the arrows, Tab) and setQuery() catch it up at once; clearing is
    // immediate.
    property string query: ""
    property string settledQuery: ""
    property int debounce: 0

    onQueryChanged: {
        if (debounce <= 0 || query.length === 0)
            applyQuery();
        else
            settleTimer.restart();
    }

    function applyQuery() {
        settleTimer.stop();
        if (settledQuery !== query)
            settledQuery = query;
    }

    Timer {
        id: settleTimer
        interval: Math.max(1, stage.debounce)
        onTriggered: stage.applyQuery()
    }
    property string hints: ""
    property var keyHandler: null
    property var wheelHandler: null
    // 0 → 1 as the scene comes in (and back as it goes).
    property real shown: 0
    // An app was launched; the scene plays it off while the launcher closes.
    property bool launching: false

    // ── Room on the screen ───────────────────────────────────────────────────

    readonly property real freeL: Services.BarLayout.reserveLeft
    readonly property real freeT: Services.BarLayout.reserveTop
    readonly property real freeW: width - Services.BarLayout.reserveLeft - Services.BarLayout.reserveRight
    readonly property real freeH: height - Services.BarLayout.reserveTop - Services.BarLayout.reserveBottom
    readonly property real cy: freeT + freeH / 2

    // ── Look ─────────────────────────────────────────────────────────────────

    readonly property string themeId: ControlStyle.themeId
    readonly property bool darkScheme: ControlStyle.darkScheme
    // Text over the darkened desktop: light whatever the scheme.
    readonly property color light: darkScheme ? Colors.on_surface : Colors.inverse_on_surface
    readonly property color accent: Services.DesktopTheme.accentOf(themeId)
    // (on newsprint, whose second accent is the paper's own ink, the spot
    // colour again)
    readonly property color accent2: ControlStyle.paper ? accent : Services.DesktopTheme.accent2Of(themeId)
    readonly property color danger: Colors.error
    readonly property string bodyFont: ControlStyle.body
    readonly property string uiFont: ControlStyle.ui
    readonly property string monoFont: ControlStyle.mono
    readonly property string displayFont: ["cyberpunk", "gothic"].includes(themeId) ? ControlStyle.ui : ControlStyle.display
    readonly property bool upper: ["hud", "cosmos", "cyberpunk", "artdeco", "wasteland", "abyss"].includes(themeId)
    readonly property real labelSpacing: Math.min(3, ControlStyle.labelSpacing)

    function label(text) {
        return ControlStyle.label(text);
    }

    function word(key) {
        return ControlStyle.word(key);
    }

    // ── Search ───────────────────────────────────────────────────────────────

    function setQuery(q) {
        field.text = q;
        field.cursorPosition = q.length;
        applyQuery();
    }

    function clearQuery() {
        field.clear();
    }

    function launch(app, action) {
        if (!app || launching)
            return;
        Services.AppRegistry.launch(app, action ?? null);
        launching = true;
        closeSoon.start();
    }

    // Long enough for the scene to show what it launched.
    Timer {
        id: closeSoon
        interval: 220
        onTriggered: stage.launcher.close()
    }

    function key(event) {
        if (launching) {
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Tab && (event.modifiers & Qt.ControlModifier)) {
            Services.LauncherStyle.cycle();
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            if (query.length > 0)
                field.clear();
            else
                launcher.close();
            event.accepted = true;
        } else if (keyHandler) {
            if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Up, Qt.Key_Down, Qt.Key_PageUp, Qt.Key_PageDown, Qt.Key_Tab, Qt.Key_Backtab, Qt.Key_Left, Qt.Key_Right].includes(event.key))
                applyQuery();
            if (keyHandler(event))
                event.accepted = true;
        }
    }

    TextInput {
        id: field
        width: 1
        height: 1
        opacity: 0
        focus: true
        text: stage.launcher.carryQuery
        onTextChanged: {
            stage.query = text;
            stage.launcher.carryQuery = text;
        }
        Keys.onPressed: event => stage.key(event)
    }

    // ── Coming and going ─────────────────────────────────────────────────────

    // The panels' surface grows from a pixel to the screen as the launcher
    // opens, and its first full-size frame comes 30-90 ms later; the scene
    // starts coming in on that frame.
    property bool waiting: true

    Component.onCompleted: {
        // Switched from the other style: the desktop is already darkened.
        if (launcher.restyled)
            scrim.opacity = 0.66;
        query = field.text;
        applyQuery();
        field.forceActiveFocus();
        startAnyway.start();
    }

    function comeIn() {
        waiting = false;
        startAnyway.stop();
        goOut.stop();
        comeIn_.restart();
    }

    Connections {
        target: stage.Window.window
        enabled: stage.waiting

        function onFrameSwapped() {
            if (stage.Window.window.width >= stage.width)
                stage.comeIn();
        }
    }

    // in case that frame never comes
    Timer {
        id: startAnyway
        interval: 250
        onTriggered: stage.comeIn()
    }

    Connections {
        target: stage.launcher

        function onClosingChanged() {
            if (stage.launcher.closing) {
                comeIn_.stop();
                goOut.restart();
            } else {
                stage.launching = false;
                stage.comeIn();
                field.forceActiveFocus();
            }
        }
    }

    ParallelAnimation {
        id: comeIn_
        NumberAnimation {
            target: scrim
            property: "opacity"
            to: 0.66
            duration: 300
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: stage
            property: "shown"
            to: 1
            duration: 560
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: goOut
        NumberAnimation {
            target: scrim
            property: "opacity"
            to: 0
            duration: 260
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            target: stage
            property: "shown"
            to: 0
            duration: 280
            easing.type: Easing.InCubic
        }
        onFinished: stage.launcher.closed()
    }

    // ── The scene ────────────────────────────────────────────────────────────

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Colors.scrim
        opacity: 0
    }

    // A click on nothing closes; the wheel is the scene's.
    MouseArea {
        anchors.fill: parent
        onClicked: stage.launcher.close()
        onWheel: wheel => {
            if (stage.wheelHandler)
                stage.wheelHandler(wheel);
        }
    }

    Item {
        id: scene
        anchors.fill: parent
    }

    // ── Which launcher ───────────────────────────────────────────────────────

    LauncherStyleSwitch {
        x: stage.width - Services.BarLayout.reserveRight - width - 36
        y: stage.freeT + 28 - (1 - stage.shown) * 16
        opacity: stage.shown
        accent: stage.accent
        light: stage.light
    }

    // The keys.
    Text {
        x: stage.freeL + 40
        y: stage.height - Services.BarLayout.reserveBottom - height - 26
        width: stage.freeW - 80
        opacity: stage.shown
        text: stage.label(stage.hints)
        elide: Text.ElideRight
        font.family: stage.uiFont
        font.pixelSize: 12
        font.letterSpacing: Math.min(2, stage.labelSpacing)
        font.capitalization: ControlStyle.caps
        color: Colors.withAlpha(stage.light, 0.45)
    }
}
