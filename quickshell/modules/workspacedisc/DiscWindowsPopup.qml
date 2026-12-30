pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import qs.services
import qs.colors
import qs.components

// What's on a workspace, beside its chamber on the disc, where the
// compositor has no live pictures of single windows (niri, Umbriel): its
// columns side by side in their own proportions, each window a tile with its
// app's icon, and the floating ones after them. Umbriel's tiles have a still
// picture of the window, the icon in their corner.
PopupWindow {
    id: popup

    property bool shown: false
    property int workspace: 1

    readonly property var windows: popup.shown ? Compositor.windowsOn(popup.workspace) : []
    readonly property var columns: {
        const tiled = [];
        for (const w of popup.windows.filter(w => !w.floating)) {
            const last = tiled[tiled.length - 1];
            if (last && last.column === w.column)
                last.tiles.push(w);
            else
                tiled.push({ column: w.column, floating: false, tiles: [w] });
        }
        return tiled.concat(popup.windows.filter(w => w.floating).map(w => ({ column: 0, floating: true, tiles: [w] })));
    }

    readonly property int stripH: 110
    readonly property int gap: 5
    readonly property int pad: 9
    readonly property real widest: 440
    readonly property real perPx: popup.stripH / Math.max(1, Compositor.focusedScreen?.height ?? 1080)
    readonly property var widths: {
        const w = popup.columns.map(c => Math.max(30, Math.max(...c.tiles.map(t => t.width)) * popup.perPx));
        const sum = w.reduce((a, b) => a + b, 0);
        return sum > popup.widest ? w.map(x => Math.max(24, x * popup.widest / sum)) : w;
    }

    visible: popup.shown && popup.windows.length > 0
    color: "transparent"

    anchor.edges: Edges.Right | Edges.Top
    anchor.gravity: Edges.Right | Edges.Bottom
    anchor.adjustment: PopupAdjustment.All
    anchor.margins.left: 8

    implicitWidth: Math.max(1, Math.ceil(strip.width) + 2 * popup.pad)
    implicitHeight: popup.stripH + 2 * popup.pad

    Rectangle {
        anchors.fill: parent
        color: Colors.bg
        border.color: Colors.withAlpha(Colors.accent, 0.35)
        border.width: 1
        radius: DesktopTheme.rad(8)

        Row {
            id: strip
            x: popup.pad
            y: popup.pad
            spacing: popup.gap

            Repeater {
                model: popup.columns

                Column {
                    id: col
                    required property int index
                    required property var modelData
                    readonly property var tiles: col.modelData.tiles
                    // Floating: its own height, in the middle.
                    readonly property real tall: col.modelData.floating
                        ? Math.max(30, Math.min(popup.stripH, col.tiles[0].height * popup.perPx)) : popup.stripH
                    readonly property real total: col.tiles.reduce((n, t) => n + t.height, 0)

                    y: (popup.stripH - col.tall) / 2
                    spacing: popup.gap

                    Repeater {
                        model: col.tiles

                        Rectangle {
                            id: tile
                            required property var modelData
                            readonly property bool here: Compositor.backend?.focusedWindow === tile.modelData.id
                            readonly property string icon: AppRegistry.iconForClass(tile.modelData.appId)

                            width: popup.widths[col.index] ?? 30
                            height: (col.tall - (col.tiles.length - 1) * popup.gap) * (col.total > 0 ? tile.modelData.height / col.total : 1 / col.tiles.length)
                            radius: DesktopTheme.rad(5)
                            color: Colors.withAlpha(Colors.accent, tile.here ? 0.2 : 0.08)
                            border.width: 1
                            border.color: Colors.withAlpha(Colors.accent, tile.here ? 0.9 : 0.3)

                            Rectangle {
                                id: cut
                                anchors.fill: still
                                radius: Math.max(0, tile.radius - 1)
                                visible: false
                                layer.enabled: tile.radius > 1
                            }

                            WindowStill {
                                id: still
                                anchors.fill: parent
                                anchors.margins: 1
                                window: Compositor.canTakeStills ? tile.modelData.id : ""
                                shrink: 0.25
                                fillMode: Image.PreserveAspectCrop
                                verticalAlignment: Image.AlignTop
                                // Its corners as the tile's.
                                layer.enabled: tile.radius > 1 && still.taken
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1.0
                                    maskSource: cut
                                }
                            }

                            Image {
                                id: badge
                                x: still.taken ? tile.width - width - 4 : (tile.width - width) / 2
                                y: still.taken ? tile.height - height - 4 : (tile.height - height) / 2
                                width: Math.max(12, Math.min(still.taken ? 18 : 32, tile.width - 8, tile.height - 6))
                                height: width
                                source: tile.icon
                                sourceSize: Qt.size(64, 64)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }
                        }
                    }
                }
            }
        }
    }
}
