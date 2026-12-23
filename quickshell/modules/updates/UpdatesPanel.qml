pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.components
import qs.colors
import qs.services as Services

// Popout hanging from the bar's far end, by the Updates atom. Lists pending
// pacman/AUR updates and offers one thing to do with them: a full system
// upgrade, in your terminal (see the Updates service). On Omarchy it says
// that Omarchy looks after them instead.
Popout {
    id: root
    // In the corner at the bar's far end (shell.qml places it): top right
    // under a top bar, bottom right over a bottom one or beside a right one,
    // bottom left beside a left one.
    alignment: Services.BarLayout.endAlignment
    // Out of the bar as one strip it's a drawer of the strip (Popout's
    // fromBar), unfolding from it (`unfold`) rather than sliding in from
    // the screen's side.
    fromBar: "updates"
    // Hidden once fully collapsed so its spinner (and any repaint) stops;
    // a zero-width but visible panel still drives frames of the whole shell.
    visible: root.opened || (root.joined ? root.unfold > 0 : root.implicitWidth > 0)
    focus: true

    readonly property string edge: Services.BarLayout.edge
    readonly property bool lying: !Services.BarLayout.vertical
    // (Out of the floating pill it's flush with the pill's end, which
    // stands in from the screen's side, and framed it lies against the
    // frame's side: that much longer along the bar.)
    readonly property real fullWidth: 460 + (root.joined && root.lying ? Services.StripShape.cornerInset : 0)
    readonly property real fullHeight: 520 + (root.joined && !root.lying ? Services.StripShape.cornerInset : 0)
    property real unfold: opened ? 1 : 0

    Behavior on unfold {
        enabled: root.joined
        NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
    }

    // As a drawer: the strip's thickness on its side, the radius (the
    // room for the fillet into the screen's side) on the far one, the
    // radius at its inner end along the bar and none at the bar's end
    // (the floating pill's end or the frame's side, in from the screen's).
    leftPadding: !root.joined ? radius : root.edge === "left" ? Services.BarLayout.size : radius
    rightPadding: !root.joined ? radius : root.edge === "right" ? Services.BarLayout.size : root.lying ? Services.StripShape.cornerInset : radius
    topPadding: !root.joined ? radius : root.edge === "top" ? Services.BarLayout.size : radius
    bottomPadding: !root.joined ? radius : root.edge === "bottom" ? Services.BarLayout.size : root.lying ? radius : Services.StripShape.cornerInset

    property bool opened: false

    readonly property var svc: Services.Updates

    // What the list's place says when there's no list.
    readonly property var message: {
        const s = root.svc;
        if (s.status === "managed")
            return { glyph: "󰋽", title: "Managed by " + s.managedBy, text: "Use " + s.managedBy + "'s own update to upgrade this system." };
        if (s.upgrading)
            return { glyph: "󰚰", title: "Upgrading in a terminal", text: "The list is checked again when that window closes." };
        if (s.status === "unavailable")
            return { glyph: "󰀦", title: "Can't check for updates", text: s.repoError || "checkupdates isn't installed (it's in pacman-contrib)." };
        if (s.status === "failed")
            return { glyph: "󰀦", title: "The update check failed", text: s.repoError || "Try again in a moment." };
        if (s.upToDate)
            return { glyph: "󰄬", title: "Everything is up to date", text: "No pending package updates" };
        if (s.status === "partial" && s.count === 0)
            return { glyph: "󰀦", title: "The AUR couldn't be checked", text: "No repository updates are waiting; AUR packages may be." };
        return null;
    }

    implicitHeight: root.joined && root.lying ? root.fullHeight * root.unfold : root.fullHeight
    implicitWidth: root.joined ? (root.lying ? root.fullWidth : root.fullWidth * root.unfold) : (opened ? root.fullWidth : 0)

    Behavior on implicitWidth {
        enabled: !root.joined
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }

    // The panel's surface; as a drawer, the drawer is, and this keeps its
    // full size against the strip while the drawer unfolds round it.
    Rectangle {
        readonly property real fullW: root.fullWidth - root.leftPadding - root.rightPadding
        readonly property real fullH: root.fullHeight - root.topPadding - root.bottomPadding
        x: root.joined && root.edge === "right" ? parent.width - width : 0
        y: root.joined && root.edge === "bottom" ? parent.height - height : 0
        width: root.joined ? fullW : parent.width
        height: root.joined ? fullH : parent.height
        color: root.joined ? "transparent" : Colors.surface
        radius: Services.DesktopTheme.rad(14)
        clip: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 14

            // ---- header -------------------------------------------------
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                MaterialIcon {
                    text: "󰚰"
                    font.pixelSize: 22
                    color: Colors.primary
                }

                StyledText {
                    text: "Updates"
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    visible: root.svc.count > 0
                    radius: Services.DesktopTheme.rad(9)
                    implicitHeight: 18
                    implicitWidth: countLabel.implicitWidth + 14
                    color: Colors.primary

                    StyledText {
                        id: countLabel
                        anchors.centerIn: parent
                        text: root.svc.count
                        color: Colors.on_primary
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }
                }

                Item { Layout.fillWidth: true }

                IconButton {
                    icon: "󰑐"
                    visible: !root.svc.managed
                    enabled: !root.svc.checking
                    opacity: root.svc.checking ? 0.4 : 1
                    onClicked: root.svc.refresh()
                }

                IconButton {
                    icon: "󰅖"
                    iconColor: Colors.error
                    onClicked: root.opened = false
                }
            }

            // ---- primary action ----------------------------------------
            // Only ever the whole system, never some packages: on Arch a
            // partial upgrade isn't supported.
            ActionButton {
                readonly property bool can: root.svc.canUpgrade && !root.svc.upgrading
                    && !root.svc.upToDate && root.svc.status !== "checking"
                visible: !root.svc.managed
                icon: "󰇚"
                label: root.svc.upgrading ? "Upgrade running…"
                    : root.svc.count > 0 ? "Update all (" + root.svc.count + ")"
                    : !root.svc.canUpgrade && root.svc.probed ? "Can't upgrade from here"
                    : root.svc.upToDate ? "System up to date"
                    : "Run a full upgrade"
                buttonColor: can ? Colors.primary_container : Colors.surface_container
                enabled: can
                opacity: can ? 1 : 0.5
                onClicked: {
                    root.svc.updateAll();
                    root.opened = false;
                }
            }

            // How it'll run, and what couldn't be checked or opened.
            StyledText {
                Layout.fillWidth: true
                visible: text !== ""
                wrapMode: Text.WordWrap
                font.pixelSize: 11
                color: root.svc.launchError || root.svc.aurStatus === "failed" ? Colors.error : Colors.on_surface_variant
                text: {
                    const s = root.svc;
                    if (s.managed || !s.probed)
                        return "";
                    if (s.launchError)
                        return s.launchError;
                    if (s.backend === "none")
                        return "There's nothing to upgrade with: install sudo, or yay or paru.";
                    const lines = [];
                    if (s.aurStatus === "failed")
                        lines.push("The AUR check failed: " + (s.aurError || "no reason given") + ". Repository updates are still listed.");
                    else if (s.aurHelper === "")
                        lines.push("AUR packages aren't checked or upgraded: install yay or paru for that.");
                    if (s.lastExitCode > 0 && !s.upgrading)
                        lines.push("The last upgrade ended with code " + s.lastExitCode + ".");
                    if (s.terminal === "")
                        lines.push("No terminal found to run the upgrade in: set $TERMINAL.");
                    return lines.join("\n");
                }
            }

            // ---- list ---------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Services.DesktopTheme.rad(12)
                color: Colors.surface_container_low
                clip: true

                ListView {
                    id: list
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 4
                    model: root.svc.updates
                    clip: true
                    visible: root.svc.count > 0 && !root.svc.upgrading

                    ScrollBar.vertical: StyledScrollBar {}

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        width: list.width - 12
                        implicitHeight: 46
                        radius: Services.DesktopTheme.rad(10)
                        color: rowHover.hovered ? Colors.surface_container_high : "transparent"

                        HoverHandler {
                            id: rowHover
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                RowLayout {
                                    spacing: 6
                                    StyledText {
                                        text: row.modelData.name
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                        Layout.maximumWidth: 220
                                    }
                                    Rectangle {
                                        visible: row.modelData.aur
                                        radius: Services.DesktopTheme.rad(6)
                                        implicitHeight: 15
                                        implicitWidth: aurTag.implicitWidth + 10
                                        color: Colors.tertiary_container
                                        StyledText {
                                            id: aurTag
                                            anchors.centerIn: parent
                                            text: "AUR"
                                            color: Colors.on_tertiary_container
                                            font.pixelSize: 9
                                            font.weight: Font.Bold
                                        }
                                    }
                                }

                                StyledText {
                                    text: row.modelData.oldVer + "  →  " + row.modelData.newVer
                                    font.pixelSize: 11
                                    color: Colors.on_surface_variant
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                        }
                    }
                }

                EmptyState {
                    visible: !list.visible && root.message !== null
                    glyph: root.message?.glyph ?? ""
                    title: root.message?.title ?? ""
                    subtitle: root.message?.text ?? ""
                }

                Spinner {
                    anchors.centerIn: parent
                    visible: !list.visible && root.message === null
                    running: visible
                }
            }
        }
    }

    // A peek (opened on hover) stays while it's in use.
    PeekWatch {
        target: "updates"
    }
}
