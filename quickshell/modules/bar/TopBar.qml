// SPDX-License-Identifier: GPL-3.0-or-later
//
// Derived from zesis-shell's widgets/bar/BarZoneRow.qml.
// Copyright (C) 2026 Squirrel Modeller (zesis-shell)
//   https://github.com/zesis-shell/zesis
// Modifications copyright (C) 2026 dhrruvsharma.
//
// Licensed under the GNU General Public License, version 3 or (at your
// option) any later version. See LICENSE in the repository root.

import QtQuick
import qs.modules.bar.components
import qs.modules.pet
import qs.services as Services
import qs.colors
import qs.components

// The bar, with drag-rearrangeable "islands". Every draggable widget is an atom
// living in an island (a group of 1+ atoms sharing a pill/tray). Islands live in
// two ordered regions, left and right, driven by the BarLayout service. The
// center media pill and the end system tray are fixed and never move.
// The pet (modules/pet) lives in the free stretches between them.
//
// On the left or right screen edge the bar stands on end: the regions run
// top and bottom, islands and their atoms stack, and dragging works along
// the bar's length. Positions and lengths along the bar (x lying, y
// standing) go through _along()/_pos()/_len().
//
// It has four forms (services/BarSettings.style): pills, each island its
// own container over the wallpaper; one strip, a band the length of the bar
// (components/StripBand) with the islands laid flat along it, a mark
// between each (components/StripDivider) and none round a group, and the
// panels that hang from it drawers of it (components/StripDrawer);
// floating, that band as a pill of its own, clear of the screen's edge and
// standing in from its sides (services/StripShape), with everything on the
// bar laid out inside it; or framed, the strip with the band carried on
// round the rest of the screen (modules/bar/BarFrame).
Item {
    id: topBar

    // The output of this bar; previews without an explicit output stay global.
    property string monitorName: ""

    // Bar popup dismissal (Omarchy test branch).
    // Observe a bar tap without taking the widget's click or drag away.
    TapHandler {
        id: barDismissTap
        gesturePolicy: TapHandler.DragThreshold
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        property string popupBeforePress: ""
        onPressedChanged: {
            if (pressed)
                popupBeforePress = Services.Opening.barPopupKey()
        }
        onTapped: {
            const previous = popupBeforePress;
            if (previous)
                Qt.callLater(() => {
                    if (Services.Opening.barPopupKey() === previous)
                        Services.Opening.dismissRequested();
                });
        }
    }

    // Fills the bar's strip (modules/bar/Bar.qml), whichever way it runs.
    anchors.fill: parent
    focus: true

    readonly property bool vertical: Services.BarLayout.vertical
    // One surface under the whole bar, the strip or the floating pill: the
    // islands lie flat on it.
    readonly property bool flat: Services.BarSettings.flat
    readonly property bool floating: Services.BarSettings.floating
    // Floating, the pill's box inside the bar's: `lift` off the screen's
    // edge and `side` in from the bar's ends (both 0 otherwise), so its
    // middle across the bar lies `shift` from the bar's own, towards the
    // inner edge.
    readonly property real lift: Services.StripShape.lift
    readonly property real side: Services.StripShape.side
    readonly property real shift: (Services.BarLayout.atTop || Services.BarLayout.atLeft ? 1 : -1) * topBar.lift / 2
    // An island's thickness across the bar.
    readonly property real islandHeight: 26
    // The room between islands, and between the ends and the first ones:
    // on one surface, with no containers to tell them apart, a little more
    // between islands than inside one; floating, the first ones clear of
    // the pill's corners; framed, as far in from the frame's sides as on
    // the strip from the screen's.
    readonly property real gap: topBar.flat ? 14 : 8
    readonly property real endMargin: topBar.floating ? Math.max(14, Services.StripShape.endR) : topBar.flat ? 14 + Services.StripShape.frame : 20

    // A point's or an item's position along the bar, and an item's length.
    function _along(p) {
        return topBar.vertical ? p.y : p.x;
    }
    function _pos(item) {
        return topBar._along(item.mapToItem(topBar, 0, 0));
    }
    function _len(item) {
        return topBar.vertical ? item.height : item.width;
    }

    // id -> widget source for the draggable atoms (listed with the rest of
    // what the bar can show in services/BarSettings). Media and tray are
    // fixed and not among them.
    readonly property var atomSources: Services.BarSettings.atomSources

    // A region's islands as the bar shows them: without the widgets hidden
    // in the bar settings, and without islands left empty by that. Hidden
    // widgets keep their place in BarLayout, so they come back where they
    // were; drops still land right, as BarLayout finds islands and
    // neighbours by the ids shown.
    function shownIslands(region) {
        const out = [];
        for (const island of region) {
            const ids = island.filter(id =>
                Services.BarSettings.shown(id)
                && (id !== "battery" || Services.Battery.onBattery)
                && (id !== "updates" || Services.Updates.checksEnabled));
            if (ids.length > 0)
                out.push(ids);
        }
        return out;
    }

    // ---- drag state -------------------------------------------------------
    property string dragAtomId: ""       // atom being dragged ("" = none)
    property var dragIslandIds: null      // whole island being dragged (null = none)
    readonly property bool dragActive: topBar.dragAtomId !== "" || topBar.dragIslandIds !== null
    property var dragGrab: null           // ItemGrabResult for the ghost image
    property real dragW: 0
    property real dragH: 0
    property point dragPos: Qt.point(0, 0)

    // Resolved drop target, recomputed as the pointer moves.
    property string dropRegion: ""
    property int dropKind: 0              // 0 none, 1 merge into island, 2 spawn at gap
    property string dropIslandFirstId: ""
    property string dropBeforeAtomId: ""

    function _containersFor(regionKey) {
        var rep = regionKey === "left" ? leftRepeater : rightRepeater;
        var arr = [];
        for (var i = 0; i < rep.count; i++) {
            var c = rep.itemAt(i);
            if (c)
                arr.push(c);
        }
        return arr;
    }

    // First island whose middle lies past px along the bar (insert before
    // it), or "" to append at the region's end.
    function _islandToInsertBefore(containers, px) {
        for (var i = 0; i < containers.length; i++) {
            var c = containers[i];
            if (px < topBar._pos(c) + topBar._len(c) / 2)
                return c.firstId;
        }
        return "";
    }

    // Within a target island, the atom to insert before, or "" to append.
    function _beforeAtomInIsland(container, px) {
        var rep = container.atomRep;
        for (var i = 0; i < rep.count; i++) {
            var slot = rep.itemAt(i);
            if (!slot)
                continue;
            if (px < topBar._pos(slot) + topBar._len(slot) / 2)
                return slot.atomId;
        }
        return "";
    }

    function beginAtomDrag(slot) {
        topBar.dragAtomId = slot.atomId;
        topBar.dragIslandIds = null;
        topBar.dragW = slot.width;
        topBar.dragH = slot.height;
        topBar.dragGrab = null;
        topBar._resetDropTarget();
        topBar.dragPos = slot.mapToItem(topBar, slot.width / 2, slot.height / 2);
        slot.grabToImage(function (result) {
            topBar.dragGrab = result;
        });
    }

    function beginIslandDrag(container) {
        topBar.dragIslandIds = container.atomIds.slice();
        topBar.dragAtomId = "";
        topBar.dragW = container.width;
        topBar.dragH = container.height;
        topBar.dragGrab = null;
        topBar._resetDropTarget();
        topBar.dragPos = container.mapToItem(topBar, container.width / 2, container.height / 2);
        container.grabToImage(function (result) {
            topBar.dragGrab = result;
        });
    }

    function _resetDropTarget() {
        topBar.dropKind = 0;
        topBar.dropRegion = "";
        topBar.dropIslandFirstId = "";
        topBar.dropBeforeAtomId = "";
    }

    function updateDrag(p) {
        topBar.dragPos = p;
        var a = topBar._along(p);
        var region = a < topBar._len(topBar) / 2 ? "left" : "right";
        topBar.dropRegion = region;
        var containers = topBar._containersFor(region);

        // Only atom drags may merge into another island; island drags reorder.
        if (topBar.dragAtomId !== "") {
            for (var i = 0; i < containers.length; i++) {
                var c = containers[i];
                var from = topBar._pos(c);
                if (a >= from && a <= from + topBar._len(c)) {
                    var solo = c.atomIds.length === 1 && c.atomIds[0] === topBar.dragAtomId;
                    if (!solo) {
                        topBar.dropKind = 1;
                        topBar.dropIslandFirstId = c.firstId;
                        topBar.dropBeforeAtomId = topBar._beforeAtomInIsland(c, a);
                        return;
                    }
                }
            }
        }

        topBar.dropKind = 2;
        topBar.dropBeforeAtomId = "";
        topBar.dropIslandFirstId = topBar._islandToInsertBefore(containers, a);
    }

    function endDrag() {
        if (topBar.dragAtomId !== "") {
            if (topBar.dropKind === 1)
                Services.BarLayout.moveAtomToIsland(topBar.dropRegion, topBar.dragAtomId, topBar.dropIslandFirstId, topBar.dropBeforeAtomId);
            else if (topBar.dropKind === 2)
                Services.BarLayout.spawnIsland(topBar.dropRegion, topBar.dragAtomId, topBar.dropIslandFirstId);
        } else if (topBar.dragIslandIds) {
            Services.BarLayout.moveIsland(topBar.dropRegion, topBar.dragIslandIds, topBar.dropIslandFirstId);
        }
        topBar.clearDrag();
    }

    // Ends a drag without dropping anything: after a drop, or when the press
    // went away without a release (the pointer left the surface).
    function clearDrag() {
        topBar.dragAtomId = "";
        topBar.dragIslandIds = null;
        topBar.dragGrab = null;
        topBar._resetDropTarget();
    }

    // ---- atom slot: one widget + its press-hold drag ---------------------
    component AtomSlot: Item {
        id: slot
        required property string regionKey
        required property string atomId
        required property string islandFirstId

        implicitWidth: atomLoader.implicitWidth
        implicitHeight: atomLoader.implicitHeight
        opacity: topBar.dragAtomId === slot.atomId ? 0.3 : 1

        Loader {
            id: atomLoader
            anchors.centerIn: parent
            source: Qt.resolvedUrl(topBar.atomSources[slot.atomId] || "")
            // Widgets show their upright face on a standing bar, and take the
            // width set for them in the bar settings.
            onLoaded: {
                if ("vertical" in item)
                    item["vertical"] = Qt.binding(() => topBar.vertical);
                if ("monitorName" in item)
                    item["monitorName"] = Qt.binding(() => topBar.monitorName);
                if ("barId" in item)
                    item["barId"] = slot.atomId;
            }
        }

        // Drag capture modelled on the window switcher's working MouseArea: it
        // owns the press, starts a drag once the pointer moves past a small
        // threshold, and lets a plain click (no drag) fall through to the
        // widget's own MouseArea below via propagateComposedEvents.
        MouseArea {
            id: dragCapture
            anchors.fill: parent
            propagateComposedEvents: true

            property real pressX: 0
            property real pressY: 0
            property bool dragStarted: false

            onPressed: mouse => {
                dragCapture.pressX = mouse.x;
                dragCapture.pressY = mouse.y;
                dragCapture.dragStarted = false;
            }
            onPositionChanged: mouse => {
                if (!dragCapture.dragStarted && (Math.abs(mouse.x - dragCapture.pressX) > 8 || Math.abs(mouse.y - dragCapture.pressY) > 8)) {
                    dragCapture.dragStarted = true;
                    topBar.beginAtomDrag(slot);
                }
                if (dragCapture.dragStarted)
                    topBar.updateDrag(slot.mapToItem(topBar, mouse.x, mouse.y));
            }
            onReleased: mouse => {
                if (dragCapture.dragStarted)
                    topBar.endDrag();
                dragCapture.dragStarted = false;
            }
            onCanceled: {
                if (dragCapture.dragStarted)
                    topBar.clearDrag();
                dragCapture.dragStarted = false;
            }
            onClicked: mouse => {
                if (!dragCapture.dragStarted)
                    mouse.accepted = false;
            }
        }
    }

    // ---- island container: 1+ atoms, with grouping chrome for 2+ ---------
    component IslandContainer: Rectangle {
        id: island
        required property string regionKey
        required property var atomIds
        required property int islandIndex

        readonly property string firstId: island.atomIds.length > 0 ? island.atomIds[0] : ""
        readonly property bool grouped: island.atomIds.length > 1
        // On the strip a group has no tray to pad: its atoms just keep
        // together, with no mark between them.
        readonly property real pad: island.grouped && !topBar.flat ? 5 : 0
        property alias atomRep: atomRep

        readonly property bool isMergeTarget: topBar.dragActive && topBar.dropKind === 1 && topBar.dropRegion === island.regionKey && topBar.dropIslandFirstId === island.firstId
        readonly property bool isBeforeTarget: topBar.dragActive && topBar.dropKind === 2 && topBar.dropRegion === island.regionKey && topBar.dropIslandFirstId === island.firstId
        readonly property bool beingDragged: topBar.dragIslandIds !== null && topBar.dragIslandIds.indexOf(island.firstId) >= 0

        // Its atoms run along the bar; across it, it is islandHeight thick.
        implicitWidth: topBar.vertical ? topBar.islandHeight : atomRow.implicitWidth + 2 * island.pad
        implicitHeight: topBar.vertical ? atomRow.implicitHeight + 2 * island.pad : topBar.islandHeight
        // Desktop themes restyle the group chrome; the HUD, Neon Noir, Art
        // Deco and Cathedral themes' is a cut-corner frame drawn below the
        // atoms instead, Broadsheet rules it, Wasteland rivets it,
        // Observatory graduates its foot, Abyss lights it from below,
        // Devaloka stands it on a temple border, Siege cuts it into
        // battlements, Sekiro tapers it like the posture gauge and Grimoire
        // grows thorns on it.
        readonly property var look: Services.DesktopTheme.look
        readonly property bool hud: look.shape === "chamfer"
        readonly property bool neon: look.shape === "neon"
        readonly property bool deco: look.shape === "deco"
        readonly property bool cusp: look.shape === "cusp"
        readonly property bool crenel: look.shape === "crenel"
        readonly property bool posture: look.shape === "posture"
        readonly property bool framed: hud || neon || deco || cusp || crenel || posture
        radius: Services.DesktopTheme.radius(island.look, 16, Math.min(width, height))
        topLeftRadius: Services.DesktopTheme.corner(island.look, radius, 0)
        topRightRadius: Services.DesktopTheme.corner(island.look, radius, 1)
        bottomRightRadius: Services.DesktopTheme.corner(island.look, radius, 2)
        bottomLeftRadius: Services.DesktopTheme.corner(island.look, radius, 3)
        color: island.grouped && !island.framed && !topBar.flat ? Services.BarSettings.group : "transparent"
        // The theme's hairline, or the outline the bar settings can put
        // round every container. On the strip, only a drop target's ring.
        border.width: topBar.flat ? (island.isMergeTarget ? 2 : 0)
            : island.framed ? 0 : island.isMergeTarget ? 2 : island.grouped && island.look.shape !== "print" ? (island.look.border || (Services.BarSettings.outline ? 1 : 0)) : 0
        border.color: island.isMergeTarget ? Services.DesktopTheme.accent : island.look.border ? Services.DesktopTheme.borderColor(island.look) : Services.BarSettings.outlineColor
        opacity: island.beingDragged ? 0.4 : 1

        // The chrome of a group (or of a drop target) in the theme's look,
        // built only for the theme in use and only while there's a group or
        // target to show: every theme's, hidden, came to half a dozen shapes
        // per island, re-traced whenever an island changed width. The
        // strip wears the theme's look instead.
        Loader {
            anchors.fill: parent
            active: !topBar.flat && (island.grouped || island.isMergeTarget)
            sourceComponent: ({
                chamfer: hudChrome,
                neon: neonChrome,
                deco: decoChrome,
                cusp: cuspChrome,
                crenel: crenelChrome,
                posture: postureChrome,
                thorn: thornChrome,
                print: printChrome,
                plate: plateChrome,
                scale: scaleChrome,
                zari: zariChrome,
                lume: lumeChrome
            })[island.look.shape] ?? null
        }

        Component {
            id: hudChrome

            HudFrame {
                fill: island.grouped ? Services.BarSettings.group : "transparent"
                stroke: island.isMergeTarget ? Colors.primary : Colors.withAlpha(Colors.on_surface, 0.12)
                strokeWidth: island.isMergeTarget ? 2 : 1
                tick: island.grouped
            }
        }

        Component {
            id: neonChrome

            NeonFrame {
                cut: 10
                fill: island.grouped ? Services.BarSettings.group : "transparent"
                stroke: island.isMergeTarget ? Services.DesktopTheme.accent2Of("cyberpunk") : Services.DesktopTheme.accentOf("cyberpunk")
                strokeWidth: island.isMergeTarget ? 2 : 1
                glow: island.grouped ? 0.5 : 0
            }
        }

        Component {
            id: decoChrome

            DecoFrame {
                cut: 4
                steps: 2
                fill: island.grouped ? Services.BarSettings.group : "transparent"
                stroke: island.isMergeTarget ? Services.DesktopTheme.accent2Of("artdeco") : Services.DesktopTheme.borderColor(island.look)
                strokeWidth: island.isMergeTarget ? 2 : 1
            }
        }

        Component {
            id: cuspChrome

            CuspFrame {
                cut: 8
                fill: island.grouped ? Services.BarSettings.group : "transparent"
                stroke: island.isMergeTarget ? Services.DesktopTheme.accent2Of("gothic") : Services.DesktopTheme.borderColor(island.look)
                strokeWidth: island.isMergeTarget ? 2 : 1
            }
        }

        Component {
            id: crenelChrome

            CrenelFrame {
                merlon: 9
                depth: 4
                fill: island.grouped ? Services.BarSettings.group : "transparent"
                stroke: island.isMergeTarget ? Services.DesktopTheme.accent2Of("siege") : Services.DesktopTheme.borderColor(island.look)
                strokeWidth: island.isMergeTarget ? 2 : 1
            }
        }

        Component {
            id: postureChrome

            PostureFrame {
                taper: 13
                fill: island.grouped ? Services.BarSettings.group : "transparent"
                stroke: island.isMergeTarget ? Services.DesktopTheme.accent2Of("sekiro") : Services.DesktopTheme.borderColor(island.look)
                strokeWidth: island.isMergeTarget ? 2 : 1
                tick: island.grouped ? 3 : 0
            }
        }

        // Grimoire: thorns growing out of the tray's hairline, above and
        // below.
        Component {
            id: thornChrome

            Item {
                visible: island.grouped

                Repeater {
                    model: [-1, 1]

                    Thorns {
                        required property int modelData
                        x: island.radius + 3
                        y: modelData < 0 ? 0 : island.height
                        width: island.width - 2 * island.radius - 6
                        dir: modelData
                        pitch: 38
                        size: 4.6
                        seed: Math.round(island.width) * 0.29 + (modelData < 0 ? 5 : 17)
                        color: Colors.withAlpha(Services.DesktopTheme.accent, 0.78)
                    }
                }
            }
        }

        // Broadsheet: the group boxed between a heavy and a thin rule.
        Component {
            id: printChrome

            Item {
                visible: island.grouped

                Repeater {
                    model: [{ y: 0, h: 2 }, { y: island.height - 1, h: 1 }]

                    Rectangle {
                        required property var modelData
                        y: modelData.y
                        width: island.width
                        height: modelData.h
                        color: Services.DesktopTheme.borderColor(island.look)
                    }
                }
            }
        }

        // Wasteland: a plate bolted at the corners.
        Component {
            id: plateChrome

            Item {
                visible: island.grouped

                Repeater {
                    model: 4

                    Rivet {
                        required property int index
                        size: 3
                        x: index % 2 === 0 ? 2 : island.width - width - 2
                        y: index < 2 ? 2 : island.height - height - 2
                    }
                }
            }
        }

        // Observatory: the group graduated along its foot.
        Component {
            id: scaleChrome

            Item {
                visible: island.grouped

                ScaleTicks {
                    x: 8
                    y: island.height - height - 1
                    width: island.width - 16
                    height: 3
                    up: true
                    step: 5
                    major: 4
                    minorLength: 1.5
                    majorLength: 3
                    color: Services.DesktopTheme.borderColor(island.look)
                    opacity: 0.7
                }
            }
        }

        // Devaloka: a temple border along its foot.
        Component {
            id: zariChrome

            Item {
                visible: island.grouped

                TempleBorder {
                    x: island.radius
                    y: island.height - height - 1
                    width: island.width - 2 * island.radius
                    height: 3
                    step: 5
                    rule: 0
                    color: Services.DesktopTheme.borderColor(island.look)
                    opacity: 0.8
                }
            }
        }

        // Abyss: lit along its foot.
        Component {
            id: lumeChrome

            Item {
                visible: island.grouped

                Rectangle {
                    x: island.radius
                    y: island.height - 2
                    width: island.width - 2 * island.radius
                    height: 1
                    color: Colors.withAlpha(Services.DesktopTheme.accent2, 0.7)
                }
            }
        }

        // On the strip, the mark parting it from the island before it, in
        // the middle of the gap between them.
        StripDivider {
            visible: topBar.flat && island.islandIndex > 0 && !island.isBeforeTarget
            vertical: topBar.vertical
            x: topBar.vertical ? island.width / 2 : -topBar.gap / 2
            y: topBar.vertical ? -topBar.gap / 2 : island.height / 2
        }

        // Insertion caret shown just before this island: left of it, or above
        // it on a standing bar.
        Rectangle {
            visible: island.isBeforeTarget
            width: topBar.vertical ? 22 : 3
            height: topBar.vertical ? 3 : 22
            radius: 1.5
            color: Services.DesktopTheme.accent
            x: topBar.vertical ? (island.width - width) / 2 : -width - 3
            y: topBar.vertical ? -height - 3 : (island.height - height) / 2
        }

        // Whole-island drag from the group's padding/gaps (grouped only). It
        // sits BELOW the atoms, so a press on an atom goes to that atom, while a
        // press on the surrounding frame or an inter-atom gap drags the group.
        // Same threshold mechanism as the atom capture above.
        MouseArea {
            id: groupCapture
            anchors.fill: parent
            enabled: island.grouped

            property real pressX: 0
            property real pressY: 0
            property bool dragStarted: false

            onPressed: mouse => {
                groupCapture.pressX = mouse.x;
                groupCapture.pressY = mouse.y;
                groupCapture.dragStarted = false;
            }
            onPositionChanged: mouse => {
                if (!groupCapture.dragStarted && (Math.abs(mouse.x - groupCapture.pressX) > 8 || Math.abs(mouse.y - groupCapture.pressY) > 8)) {
                    groupCapture.dragStarted = true;
                    topBar.beginIslandDrag(island);
                }
                if (groupCapture.dragStarted)
                    topBar.updateDrag(island.mapToItem(topBar, mouse.x, mouse.y));
            }
            onReleased: mouse => {
                if (groupCapture.dragStarted)
                    topBar.endDrag();
                groupCapture.dragStarted = false;
            }
            onCanceled: {
                if (groupCapture.dragStarted)
                    topBar.clearDrag();
                groupCapture.dragStarted = false;
            }
        }

        // The atoms, in a row, or a column on a standing bar. (Only columns
        // is set: switching rows and columns over would pass through a
        // 1x1 grid.)
        Grid {
            id: atomRow
            anchors.centerIn: parent
            columns: topBar.vertical ? 1 : Math.max(1, atomRep.count)
            spacing: island.grouped ? 4 : 0
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            Repeater {
                id: atomRep
                model: island.atomIds
                AtomSlot {
                    required property var modelData
                    regionKey: island.regionKey
                    atomId: modelData
                    islandFirstId: island.firstId
                }
            }
        }
    }

    // ---- the strip ----------------------------------------------------------
    // As one surface, the band under everything on the bar: the whole of
    // the bar's strip or, floating, the pill's box inside it. Framed, it
    // turns down into the frame's sides at its ends (modules/bar/BarFrame has
    // the rest of the frame).
    Loader {
        x: topBar.vertical ? (Services.BarLayout.atLeft ? topBar.lift : 0) : topBar.side
        y: topBar.vertical ? topBar.side : (Services.BarLayout.atTop ? topBar.lift : 0)
        width: topBar.vertical ? topBar.width - topBar.lift : topBar.width - 2 * topBar.side
        height: topBar.vertical ? topBar.height - 2 * topBar.side : topBar.height - topBar.lift
        active: topBar.flat
        sourceComponent: StripBand {
            origin: topBar.side
            sides: Services.StripShape.frame
            leanStart: Services.StripShape.leanStart
            leanEnd: Services.StripShape.leanEnd
        }
    }

    // ---- bar content ------------------------------------------------------
    Item {
        id: content
        anchors.fill: parent

        // Declared first, so it passes behind the islands as it crosses. The
        // pet walks along the bar: on a standing bar its track is turned on
        // its side, head to the screen edge, so its x runs up a left bar and
        // down a right one.
        Item {
            id: petTrack

            readonly property bool upward: topBar.vertical && Services.BarLayout.atLeft

            width: topBar.vertical ? content.height : content.width
            // (Its floor is the bar's inner edge but on a bottom bar, where
            // it's the screen's: the floating pill's outer edge there.)
            height: topBar.vertical ? content.width : content.height - (Services.BarLayout.atBottom ? topBar.lift : 0)
            transformOrigin: Item.TopLeft
            rotation: !topBar.vertical ? 0 : petTrack.upward ? -90 : 90
            x: topBar.vertical && !petTrack.upward ? content.width : 0
            y: petTrack.upward ? content.height : 0

            // Shared home output (Omarchy test branch).
            // Create one companion, not just a hidden duplicate on other
            // bars. Preserve instances used without a monitor (previews).
            Loader {
                anchors.fill: parent
                active: !topBar.monitorName || topBar.monitorName === Services.HomeOutput.name
                sourceComponent: Component {
                    BarPet {
                        id: barPet

                        // Whether all of it is in a free stretch, not crossing an
                        // island (BarPet keeps 8 px clear of them).
                        readonly property bool clear: barPet.gaps.some(s => barPet.px >= s[0] + barPet.figW / 2 && barPet.px <= s[1] - barPet.figW / 2)

                        anchors.fill: parent
                        reversed: petTrack.upward
                        // On one surface there's no container to hide it as it
                        // passes behind an island: it's ghosted there instead,
                        // unless held.
                        opacity: topBar.flat && barPet.placed && !barPet.clear && !barPet.dragging && !barPet.falling ? 0.22 : 1

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 160
                            }
                        }

                        gaps: {
                            const pad = 8;
                            const v = topBar.vertical;
                            const l = (v ? leftRow.y + leftRow.height : leftRow.x + leftRow.width) + pad;
                            const r = (v ? rightRow.y : rightRow.x) - pad;
                            const m0 = (v ? mediaPill.y : mediaPill.x) - pad;
                            const m1 = (v ? mediaPill.y + mediaPill.height : mediaPill.x + mediaPill.width) + pad;
                            const spans = mediaPill.visible ? [[l, m0], [m1, r]] : [[l, r]];
                            if (!petTrack.upward)
                                return spans;
                            // Up the bar, its x counts from the bottom.
                            const n = petTrack.width;
                            return spans.map(s => [n - s[1], n - s[0]]).reverse();
                        }
                    }
                }
            }
        }

        // The start region: from the left end, or from the top. (Placed by
        // x/y, not anchors: anchors swapped by bindings are briefly both
        // set, and a left anchor with a horizontalCenter one fixes the width
        // for good.)
        Grid {
            id: leftRow
            x: topBar.vertical ? (parent.width - width) / 2 + topBar.shift : topBar.side + topBar.endMargin
            y: topBar.vertical ? topBar.side + topBar.endMargin : (parent.height - height) / 2 + topBar.shift
            // One column standing, else one per item shown (see atomRow).
            columns: topBar.vertical ? 1 : Math.max(1, leftRepeater.count + (leftCaret.visible ? 1 : 0))
            spacing: topBar.gap
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter

            Repeater {
                id: leftRepeater
                model: topBar.shownIslands(Services.BarLayout.left)
                IslandContainer {
                    required property var modelData
                    required property int index
                    regionKey: "left"
                    atomIds: modelData
                    islandIndex: index
                }
            }

            // Append caret for the left region.
            Rectangle {
                id: leftCaret
                visible: topBar.dragActive && topBar.dropKind === 2 && topBar.dropRegion === "left" && topBar.dropIslandFirstId === ""
                width: topBar.vertical ? 22 : 3
                height: topBar.vertical ? 3 : 22
                radius: 1.5
                color: Colors.primary
            }
        }

        MediaPill {
            id: mediaPill
            monitorName: topBar.monitorName
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: topBar.vertical ? topBar.shift : 0
            anchors.verticalCenterOffset: topBar.vertical ? 0 : topBar.shift
        }

        // The end region, up to the tray: to the right end, or the bottom.
        Grid {
            id: rightRow
            x: topBar.vertical ? (parent.width - width) / 2 + topBar.shift : parent.width - width - topBar.side - topBar.endMargin
            y: topBar.vertical ? parent.height - height - topBar.side - topBar.endMargin : (parent.height - height) / 2 + topBar.shift
            columns: topBar.vertical ? 1 : Math.max(1, rightRepeater.count + (rightCaret.visible ? 1 : 0) + (tray.visible ? 1 : 0))
            spacing: topBar.gap
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter

            Repeater {
                id: rightRepeater
                model: topBar.shownIslands(Services.BarLayout.right)
                IslandContainer {
                    required property var modelData
                    required property int index
                    regionKey: "right"
                    atomIds: modelData
                    islandIndex: index
                }
            }

            // Append caret for the right region (before the tray).
            Rectangle {
                id: rightCaret
                visible: topBar.dragActive && topBar.dropKind === 2 && topBar.dropRegion === "right" && topBar.dropIslandFirstId === ""
                width: topBar.vertical ? 22 : 3
                height: topBar.vertical ? 3 : 22
                radius: 1.5
                color: Colors.primary
            }

            SystemTray {
                id: tray
                vertical: topBar.vertical
            }
        }

        // On the strip, the mark between the last island and the tray.
        StripDivider {
            visible: topBar.flat && tray.visible && rightRepeater.count > 0 && !rightCaret.visible
            vertical: topBar.vertical
            x: topBar.vertical ? rightRow.x + rightRow.width / 2 : rightRow.x + tray.x - topBar.gap / 2
            y: topBar.vertical ? rightRow.y + tray.y - topBar.gap / 2 : rightRow.y + rightRow.height / 2
        }
    }

    // ---- drag ghost overlay ----------------------------------------------
    // It follows the pointer along the bar and is kept inside the bar's
    // strip across it (the floating pill's box): the bar is its own 42px
    // surface.
    Item {
        id: ghostLayer

        // Where the strip starts across the bar, and its thickness.
        readonly property real from: Services.BarLayout.atTop || Services.BarLayout.atLeft ? topBar.lift : 0
        readonly property real across: (topBar.vertical ? topBar.width : topBar.height) - topBar.lift
        readonly property real ghostX: topBar.vertical
            ? Math.max(ghostLayer.from, Math.min(ghostLayer.from + ghostLayer.across - topBar.dragW, topBar.dragPos.x - topBar.dragW / 2))
            : topBar.dragPos.x - topBar.dragW / 2
        readonly property real ghostY: topBar.vertical
            ? topBar.dragPos.y - topBar.dragH / 2
            : Math.max(ghostLayer.from, Math.min(ghostLayer.from + ghostLayer.across - topBar.dragH, topBar.dragPos.y - topBar.dragH / 2))

        anchors.fill: parent
        z: 1000
        visible: topBar.dragActive

        Rectangle {
            // Placeholder until the grabbed image is ready; on the strip,
            // where the widgets have no container of their own, the band's
            // colour behind the ghost all along, ringed in the accent.
            visible: topBar.dragActive && (topBar.flat || !topBar.dragGrab || ghost.status !== Image.Ready)
            x: ghostLayer.ghostX
            y: ghostLayer.ghostY
            width: topBar.dragW
            height: topBar.dragH
            radius: topBar.flat ? Services.DesktopTheme.radius(Services.DesktopTheme.look, 14, Math.min(width, height)) : 14
            color: topBar.flat ? Services.BarSettings.fill : Colors.surface_container
            border.width: topBar.flat ? 1 : 0
            border.color: Colors.withAlpha(Services.DesktopTheme.accent, 0.7)
            opacity: topBar.flat ? 0.95 : 0.85
        }

        Image {
            id: ghost
            visible: topBar.dragActive && topBar.dragGrab && status === Image.Ready
            source: topBar.dragGrab ? topBar.dragGrab.url : ""
            x: ghostLayer.ghostX
            y: ghostLayer.ghostY
            width: topBar.dragW
            height: topBar.dragH
            opacity: 0.9
        }
    }
}
