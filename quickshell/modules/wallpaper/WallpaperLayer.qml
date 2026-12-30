pragma ComponentBehavior: Bound
import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Wayland
import qs.colors
import qs.modules.desktoptheme
import qs.services as Services

// The desktop background, one window per screen on the Background layer: the
// wallpaper (services/WallpaperEngine) and, over it in the same surface, the
// active desktop theme's layer. Desktop widgets and windows sit above.
//
// Two slots take turns: the new wallpaper loads into the hidden one, the
// theme's transition (shaders/wallpaper_transition.frag) runs from the shown
// one to it, then they swap. A slot draws a still image, an animated GIF/WebP
// or a muted, looping video; those play only while the screen's workspace has
// no fullscreen or tiled window over them. Idle, it is just that one item. A
// theme layer that reworks the wallpaper itself (Broadsheet's halftone) gets
// a texture of all this, transitions included, which exists only while it's
// wanted.
//
// A Wallpaper Engine wallpaper (a folder) is drawn by linux-wallpaperengine
// under this window: its slot shows a still of it, which fades away once
// the live one is up (WallpaperEngine.engineShowing), and is transparent
// from then on, so a transition away from it runs over the live wallpaper.
// The window itself is transparent for that; its colour is an item.
Scope {
    Variants {
        // None while another program draws the wallpaper (a wallpaper
        // command is set).
        model: Services.WallpaperEngine.external ? [] : Quickshell.screens

        PanelWindow {
            id: win

            required property ShellScreen modelData

            // Transition per desktop theme (see the shader).
            readonly property var modes: ({ "": 0, hud: 1, terminal: 2, cosmos: 3, zen: 4, xianxia: 5, cyberpunk: 6, wabisabi: 7, artdeco: 8, gothic: 9, newspaper: 10, wasteland: 11, observatory: 12, abyss: 13, devaloka: 14, siege: 15, sekiro: 16, grimoire: 17 })
            readonly property int mode: modes[Services.DesktopTheme.enabled ? Services.DesktopTheme.theme : ""] ?? 0

            property Wall front: imgA
            readonly property Wall back: front === imgA ? imgB : imgA
            property real progress: 0
            property bool waiting: false
            // Animated wallpapers play only while they can be seen: not under
            // a fullscreen window, and not behind tiled windows (which leave
            // just the gaps; Qt also spins its render thread on a video
            // surface the compositor stops drawing). Floating windows don't
            // count.
            readonly property bool covered: Services.Compositor.covered(modelData)
            readonly property bool playing: !covered
            // linux-wallpaperengine shows through (now, or as a transition
            // goes to or from it).
            readonly property bool seeThrough: front.kind === "engine" || (!!back.path && back.kind === "engine")

            // linux-wallpaperengine pauses when every screen is covered.
            onCoveredChanged: Services.WallpaperEngine.setCovered(modelData.name, covered)

            function show(path) {
                if (!path)
                    return;
                if (!front.path) {
                    front.path = path;
                    return;
                }
                if (front.path === path)
                    return;
                if (anim.running) {
                    anim.stop();
                    finish();
                }
                back.path = path;
                // (The one retired under the picker, picked again: the
                // same path, so onPathChanged doesn't clear it.)
                back.retired = false;
                waiting = true;
                if (back.ready)
                    start();
            }

            function start() {
                waiting = false;
                progress = 0;
                // Under the picker's chosen card: straight in.
                if (Services.WallpaperEngine.pickerCovers === modelData.name) {
                    finish();
                    return;
                }
                anim.duration = ({ 1: 1300, 4: 1500, 6: 950, 7: 1400, 8: 1400, 9: 1500, 10: 1600, 11: 1500, 12: 1500, 13: 1600, 14: 1500, 15: 1600, 16: 1400, 17: 1700 })[mode] ?? 1100;
                anim.start();
            }

            function finish() {
                const old = front;
                front = back;
                front.retired = false;
                progress = 0;
                // Under the picker's chosen card the old one only pauses:
                // unloading a video stalls the shell for a moment, which
                // the card would show. It goes after the picker.
                if (Services.WallpaperEngine.pickerCovers === modelData.name)
                    old.retired = true;
                else
                    old.path = "";
                Services.WallpaperEngine.drawn = front.path;
            }

            function unloadRetired() {
                for (const w of [imgA, imgB]) {
                    if (w.retired && w !== front)
                        w.path = "";
                }
            }

            screen: modelData
            // Over linux-wallpaperengine, which is on the Background layer. On
            // Hyprland a layer rule orders the two; niri and Umbriel stack a
            // layer's surfaces as they came, and it comes later, so there this
            // goes up a layer while it runs. (The widgets, made after this,
            // stay over it on the Bottom layer too.) Also until it's known
            // whether it does: down for a moment as the shell reloads, this
            // would be hidden by it, and niri has nothing hidden drawn again,
            // which is when a new layer takes effect.
            WlrLayershell.layer: !Services.Compositor.isHyprland && (Services.WallpaperEngine.engineDir !== "" || !Services.WallpaperEngine.engineKnown)
                ? WlrLayer.Bottom : WlrLayer.Background
            WlrLayershell.namespace: "quickshell:wallpaper"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            color: "transparent"
            mask: Region {}

            Component.onCompleted: {
                Services.WallpaperEngine.setCovered(modelData.name, covered);
                show(Services.WallpaperEngine.current);
            }

            Rectangle {
                anchors.fill: parent
                visible: !win.seeThrough
                color: Colors.background
            }

            Connections {
                target: Services.WallpaperEngine

                function onCurrentChanged() {
                    win.show(Services.WallpaperEngine.current);
                }

                function onPickerCoversChanged() {
                    if (Services.WallpaperEngine.pickerCovers !== win.modelData.name)
                        retireTimer.restart();
                }
            }

            // Not as the picker goes (its own player unloads then).
            Timer {
                id: retireTimer
                interval: 1500
                onTriggered: win.unloadRetired()
            }

            // One slot: whatever `path` is, cropped to fill the screen.
            component Wall: Item {
                id: wall

                property string path: ""
                // Replaced under the picker, paused till it's unloaded,
                // and not drawn meanwhile: a Wallpaper Engine still in
                // front fades once the live one is up, and the old
                // wallpaper must not show through it.
                property bool retired: false
                readonly property string kind: Services.WallpaperEngine.kind(path)
                // Something to show (a video: its first frame is decoded).
                readonly property bool ready: !!loader.item && loader.item.ready
                readonly property bool failed: !!loader.item && loader.item.failed

                anchors.fill: parent
                visible: !retired

                onPathChanged: retired = false
                onReadyChanged: {
                    if (ready && win.waiting && wall === win.back)
                        win.start();
                    // The first wallpaper: no transition.
                    if (ready && wall === win.front)
                        Services.WallpaperEngine.drawn = wall.path;
                }
                onFailedChanged: {
                    if (failed && wall === win.back)
                        win.waiting = false;
                }

                Loader {
                    id: loader
                    anchors.fill: parent
                    // (The kind worked out here, from the path, not read
                    // from wall.kind: that can still be the last path's
                    // when this re-evaluates, and a Wallpaper Engine folder
                    // was opened as an image.)
                    sourceComponent: {
                        const kind = Services.WallpaperEngine.kind(wall.path);
                        return !wall.path ? null : kind === "engine" ? engine : kind === "video" ? video : kind === "animated" ? animated : still;
                    }
                }

                // A Wallpaper Engine wallpaper: its still, until it's live
                // underneath (then nothing: it's let go once faded).
                Component {
                    id: engine

                    Image {
                        id: engineStill

                        readonly property bool revealed: wall === win.front && Services.WallpaperEngine.engineShowing === wall.path
                        readonly property string stillPath: Services.WorkshopWallpapers.stillOf(wall.path)
                        readonly property bool ready: revealed || status === Image.Ready || status === Image.Error
                            || (!stillPath && Services.WorkshopWallpapers.scanned)
                        readonly property bool failed: false

                        source: stillPath && !(revealed && opacity === 0) ? "file://" + stillPath : ""
                        // As linux-wallpaperengine will draw it.
                        fillMode: Services.WorkshopWallpapers.scaling === "fill" ? Image.PreserveAspectCrop : Image.Stretch
                        sourceSize: Qt.size(Math.max(1, win.width), Math.max(1, win.height))
                        asynchronous: true
                        cache: false
                        smooth: true
                        visible: opacity > 0
                        opacity: revealed ? 0 : 1

                        Behavior on opacity {
                            NumberAnimation { duration: 600; easing.type: Easing.InOutQuad }
                        }
                    }
                }

                Component {
                    id: still

                    Image {
                        readonly property bool ready: status === Image.Ready
                        readonly property bool failed: status === Image.Error

                        source: "file://" + wall.path
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(Math.max(1, win.width), Math.max(1, win.height))
                        asynchronous: true
                        cache: false
                        smooth: true
                    }
                }

                // Frames are decoded as they're shown (cache: false), not
                // all held in memory.
                Component {
                    id: animated

                    AnimatedImage {
                        readonly property bool ready: status === Image.Ready
                        readonly property bool failed: status === Image.Error

                        source: "file://" + wall.path
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        smooth: true
                        playing: true
                        paused: !win.playing || wall.retired
                    }
                }

                // Muted (no audio output at all) and looping. It plays until
                // its first frame is up even when paused, so it never shows
                // black.
                Component {
                    id: video

                    Item {
                        id: clip

                        property bool shown: false
                        readonly property bool ready: shown
                        readonly property bool failed: player.error !== MediaPlayer.NoError

                        function sync() {
                            if ((win.playing && !wall.retired) || !shown)
                                player.play();
                            else
                                player.pause();
                        }

                        Component.onCompleted: sync()

                        Connections {
                            target: win

                            function onPlayingChanged() {
                                clip.sync();
                            }
                        }

                        Connections {
                            target: wall

                            function onRetiredChanged() {
                                clip.sync();
                            }
                        }

                        MediaPlayer {
                            id: player
                            source: "file://" + wall.path
                            loops: MediaPlayer.Infinite
                            videoOutput: output
                            onErrorOccurred: (error, errorString) => console.warn("wallpaper:", errorString)
                        }

                        VideoOutput {
                            id: output
                            anchors.fill: parent
                            fillMode: VideoOutput.PreserveAspectCrop
                        }

                        Connections {
                            target: output.videoSink

                            function onVideoFrameChanged() {
                                if (!clip.shown) {
                                    clip.shown = true;
                                    clip.sync();
                                }
                            }
                        }
                    }
                }
            }

            // The wallpaper as drawn: both slots and the transition. The
            // transition reads the slots through textures that live only
            // while it runs (so a video keeps moving through it).
            Item {
                id: stack
                anchors.fill: parent

                Wall {
                    id: imgA
                    z: win.front === imgA ? 1 : 0
                }

                Wall {
                    id: imgB
                    z: win.front === imgB ? 1 : 0
                }

                ShaderEffectSource {
                    id: fromSource
                    anchors.fill: parent
                    visible: false
                    sourceItem: anim.running ? win.front : null
                    textureSize: Qt.size(width * win.modelData.devicePixelRatio, height * win.modelData.devicePixelRatio)
                }

                ShaderEffectSource {
                    id: toSource
                    anchors.fill: parent
                    visible: false
                    sourceItem: anim.running ? win.back : null
                    textureSize: fromSource.textureSize
                }

                ShaderEffect {
                    anchors.fill: parent
                    z: 2
                    visible: anim.running

                    property var fromTex: fromSource
                    property var toTex: toSource
                    property real progress: win.progress
                    property real mode: win.mode
                    property real aspect: width / Math.max(1, height)
                    property color edgeColor: Services.DesktopTheme.accent
                    property vector4d fromRect: Qt.vector4d(0, 0, 1, 1)
                    property vector4d toRect: Qt.vector4d(0, 0, 1, 1)

                    fragmentShader: Qt.resolvedUrl("../../shaders/wallpaper_transition.frag.qsb")
                }
            }

            // Only when the theme layer reworks the wallpaper.
            ShaderEffectSource {
                id: stackTexture
                width: win.width
                height: win.height
                visible: false
                sourceItem: (themeLoader.item as ThemeLayer)?.usesWallpaper ? stack : null
            }

            NumberAnimation {
                id: anim
                target: win
                property: "progress"
                from: 0
                to: 1
                easing.type: Easing.InOutCubic
                onFinished: win.finish()
            }

            Loader {
                id: themeLoader
                anchors.fill: parent
                z: 3
                active: Services.DesktopTheme.enabled
                sourceComponent: ThemeLayer {
                    wallpaper: stackTexture
                }
            }
        }
    }
}
