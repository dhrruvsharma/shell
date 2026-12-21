// SPDX-License-Identifier: GPL-3.0-or-later
// Workspace/app icon atom for the Omarchy test branch.
pragma ComponentBehavior: Bound
import QtQuick
import qs.services as Services
import qs.components as Components

Item {
    id: root

    // TopBar's atom loader sets this for left/right bars.
    property bool vertical: false
    property string monitorName: ""
    readonly property int activeWorkspaceId: root.comp.activeWorkspaceIdOnMonitor(root.monitorName)
    readonly property int iconLimit: 3
    readonly property var comp: Services.Compositor
    readonly property var bar: Services.BarSettings
    readonly property var look: Services.DesktopTheme.look
    readonly property color activeFill: bar.glyph
    readonly property color activeInk: bar.readableOn(activeFill)

    // Existing workspaces on this output, including its active empty one.
    // Previews and Niri retain the original global/focused-output behavior.
    readonly property var ids: {
        const result = root.comp.workspaceIdsOnMonitor(root.monitorName).filter(n => n > 0);
        const active = root.activeWorkspaceId;
        if (active > 0 && !result.includes(active))
            result.push(active);
        // Never invent workspace 1 on another monitor during a hotplug.
        if (result.length === 0 && (!root.monitorName || root.comp.isNiri) && root.comp.exists(1))
            result.push(1);
        return result.sort((a, b) => a - b);
    }

    // Select the window represented by the icon, not its application class.
    function focusClient(client) {
        if (!client)
            return;
        if (root.comp.isNiri) {
            if (client.id !== undefined && client.id !== null)
                Services.Niri.focusWindow(client.id);
            return;
        }

        // Use the same address selector as WindowThumbnail.qml.
        const raw = String(client.address ?? "");
        const address = raw.toLowerCase().startsWith("0x") ? raw : "0x" + raw;
        if (!/^0x[0-9a-f]+$/i.test(address)) {
            console.warn("WorkspaceApps: cannot focus window without a valid address");
            return;
        }
        Services.Hyprland.dispatch("focuswindow address:" + address);
    }

    implicitWidth: workspaceStrip.implicitWidth
    implicitHeight: workspaceStrip.implicitHeight

    Text {
        id: defaultWorkspaceFont
        visible: false
    }

    Grid {
        id: workspaceStrip
        anchors.centerIn: parent
        columns: root.vertical ? 1 : Math.max(1, root.ids.length)
        spacing: 4
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Repeater {
            model: root.ids

            delegate: Components.BarPill {
                id: tile
                required property int modelData
                readonly property int ws: modelData
                readonly property var clients: root.comp.windowsOn(ws)
                readonly property bool current: root.activeWorkspaceId === ws
                readonly property color ink: current ? root.activeInk : root.bar.ink
                readonly property int shownIcons: Math.min(root.iconLimit, clients.length)
                readonly property int extra: Math.max(0, clients.length - shownIcons)

                vertical: root.vertical
                interactive: false
                text: ""

                width: root.vertical ? 30 :
                    Math.max(28, contents.implicitWidth + horizontalPadding)
                height: root.vertical ?
                    Math.max(28, contents.implicitHeight + 10) : implicitHeight

                color: current ? root.activeFill : root.bar.atom
                // Monsoon Glass material (Omarchy test branch).
                // The workspace label uses its own ink rather than BarPill's
                // empty text label; calculate the glass against that ink.
                glassInk: tile.ink

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.comp.exists(tile.ws))
                            root.comp.goTo(tile.ws);
                    }
                }

                Grid {
                    id: contents
                    anchors.centerIn: parent
                    columns: root.vertical ? 1 : 1 + tile.shownIcons + (tile.extra > 0 ? 1 : 0)
                    spacing: 5
                    horizontalItemAlignment: Grid.AlignHCenter
                    verticalItemAlignment: Grid.AlignVCenter

                    Text {
                        text: tile.ws
                        font.pixelSize: Math.max(10, 13 + root.look.sizeDelta)
                        font.family: root.look.font || defaultWorkspaceFont.font.family
                        font.weight: root.look.weight
                        font.letterSpacing: root.look.letterSpacing
                        color: tile.ink
                        opacity: tile.current || tile.clients.length > 0 ? 1 : 0.55
                    }

                    Repeater {
                        model: tile.clients.slice(0, root.iconLimit)

                        delegate: Item {
                            id: app
                            required property var modelData
                            readonly property string appId: root.comp.appIdOf(modelData)
                            readonly property string iconSource: appId ?
                                Services.AppRegistry.iconForClass(appId) : ""

                            width: 17
                            height: 17

                            Image {
                                id: appImage
                                anchors.fill: parent
                                source: app.iconSource
                                sourceSize: Qt.size(34, 34)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                            }

                            // Neutral placeholder if no icon is available.
                            Rectangle {
                                anchors.centerIn: parent
                                visible: appImage.status !== Image.Ready
                                width: 10
                                height: 10
                                radius: 2
                                color: "transparent"
                                border.width: 1
                                border.color: tile.ink
                                opacity: 0.6
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -2
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                propagateComposedEvents: false
                                onClicked: mouse => {
                                    mouse.accepted = true;
                                    root.focusClient(app.modelData);
                                }
                            }
                        }
                    }

                    Text {
                        visible: tile.extra > 0
                        text: "+" + tile.extra
                        font.pixelSize: Math.max(10, 10 + root.look.sizeDelta)
                        font.family: root.look.font || defaultWorkspaceFont.font.family
                        font.weight: root.look.weight
                        color: tile.ink
                    }
                }
            }
        }
    }
}
