pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell.Io
import qs.colors
import qs.services as Services

// One island atom in the top bar: a 28px rounded pill with centred text.
// A desktop theme restyles it through `look` (shape, type, hairline border);
// the HUD theme's chamfered tags are masked with HudMask and get an accent
// tick, Neon Noir's cut-corner tags are masked with NeonMask under a neon
// outline, Wabi-sabi's pebbles round each corner differently, Art Deco's
// step in at the corners under a gold line (DecoMask), Cathedral's are
// cusped (CuspMask), Broadsheet's are ruled above and below like a
// newspaper deck, Wasteland's are riveted plates, Observatory's are
// graduated along the foot like an instrument's scale, Abyss's are backlit
// keys with a light strip, Devaloka's stand on a sari's temple border,
// Siege's are cut into battlements along the top (CrenelMask), Sekiro's
// taper to a point at each end like the posture gauge (PostureMask), and
// Grimoire's are grown over with thorns above and below.
// Widget colours are kept either way.
//
// Its colours are the bar settings' (services/BarSettings): the wallpaper's
// container surface by default, or a tone or colour picked there, faded by
// the transparency set there, with an outline round it when that's on and
// the theme draws none of its own. On the bar as one strip, or floating,
// it has no container of its own (the strip, components/StripBand, is the
// container and wears the theme's trim): it lies flat on it, washed with
// its text's colour under the pointer when it does something.
//
// Its width is its text's, or the width set for its widget (`barId`) in
// the bar settings; `maxWidth` (0 = unbounded) caps the first, for the
// pills with variable-length labels. Text that doesn't fit is cut short
// and scrolled through like the media pill's (components/MarqueeText), on
// hover, always or never as the settings say.
//
// A widget that opens a panel names it in `opens` (a services/Opening
// target): a click opens it, or the pointer resting on it when the bar's
// panels are set to open on hover. `opensArg` gives what the panel needs
// to hang from it (the calendar: where the clock sits).
//
// On a standing bar (left or right screen edge) the bar sets `vertical`: the
// pill keeps its thickness and shows a compact upright face instead, `vIcon`
// over `vLabel`, each shrunk to fit. By default the text splits at its first
// space (glyph, then value); widgets whose text doesn't split that way set
// them.
Rectangle {
    id: root

    property string text: ""
    property color textColor: Services.BarSettings.ink
    property int fontPixelSize: 15
    property int horizontalPadding: 16
    property int maxWidth: 0
    property bool vertical: false
    // Monsoon water lens (Omarchy test branch).
    // Explicit opt-in for the Clock, and only on its long horizontal face.
    property bool monsoonWaterLens: false
    readonly property bool monsoonLensActive: root.monsoonWaterLens
        && Services.DesktopTheme.theme === "monsoon" && !root.vertical
        && root.visible && root.width >= 86 && root.height >= 18
    // The TopBar supplies this to each loaded atom.
    property string monitorName: ""
    // Which of the bar's widgets this is (TopBar and the settings' preview
    // set it), for the width set for it.
    property string barId: ""
    // Hovered, as far as scrolling goes, when something over the pill takes
    // the pointer (the settings' preview).
    property bool forceHover: false
    // The width set for it (0: as wide as its text), on a lying bar: a
    // standing one keeps its upright face.
    readonly property real setWidth: root.vertical ? 0 : Services.BarSettings.widthOf(root.barId)
    // As wide as its text, with its padding.
    readonly property real naturalWidth: label.implicitWidth + root.horizontalPadding
    readonly property var _parts: {
        const t = root.text;
        const i = t.indexOf(" ");
        return i < 0 ? [t, ""] : [t.slice(0, i), t.slice(i + 1).trim()];
    }
    // On the strip, a text that starts with a glyph (a Nerd Font icon) has
    // it in the glyph colour (BarSettings.glyph), unless the widget colours
    // its text itself.
    readonly property bool _glyphFirst: /^(?:[\uE000-\uF8FF]|[\uD800-\uDBFF][\uDC00-\uDFFF])$/.test(root._parts[0])
    readonly property bool glyphTinted: root.flat && root._glyphFirst && Qt.colorEqual(root.textColor, Services.BarSettings.ink)
    readonly property bool tintGlyph: root.glyphTinted && !root.vertical
    function _esc(s) {
        return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/ /g, "&nbsp;");
    }
    readonly property string _tinted: "<font color=\"" + Services.BarSettings.hex(Services.BarSettings.glyph) + "\">" + root._esc(root._parts[0]) + "</font>" + root._esc(root.text.slice(root._parts[0].length))
    property string vIcon: root._parts[0]
    property string vLabel: root._parts[1]
    property int vIconSize: 15
    property int vLabelSize: 11
    // Optional command to run on click, e.g. ["qs", "ipc", "call", "controlCenter", "changeVisible"].
    property var command: null
    // The panel it opens (see above), and a function giving its argument.
    property string opens: ""
    property var opensArg: null
    // Drawn as a picture of itself (the customizer's plates): it opens
    // nothing.
    property bool preview: false
    property bool interactive: root.command !== null || root.opens !== ""
    property alias cursorShape: mouse.cursorShape
    readonly property var look: Services.DesktopTheme.look
    // Monsoon Glass material (Omarchy test branch).
    // Some derived atoms (workspace icons) supply their own ink.
    property color glassInk: root.textColor
    readonly property bool glassEnabled: Services.DesktopTheme.theme === "monsoon" && root.color.a > 0

    MonsoonGlass {
        id: pillGlass
        active: root.glassEnabled
        base: root.color
        ink: root.glassInk
    }

    // A gradient replaces the flat FILL only. The original color property
    // still belongs to each widget, including its active/inactive states.
    property Gradient pillGlassGradient: Gradient {
        GradientStop { position: 0.00; color: pillGlass.rim }
        GradientStop { position: 0.13; color: pillGlass.shoulder }
        GradientStop { position: 0.36; color: pillGlass.body }
        GradientStop { position: 0.73; color: pillGlass.depth }
        GradientStop { position: 0.91; color: pillGlass.lower }
        GradientStop { position: 1.00; color: pillGlass.reflected }
    }
    // On the bar as one surface (one strip, or floating): no container,
    // mask or trim of its own.
    readonly property bool flat: Services.BarSettings.flat
    readonly property bool hud: look.shape === "chamfer"
    readonly property bool neon: look.shape === "neon"
    readonly property bool deco: look.shape === "deco"
    readonly property bool cusp: look.shape === "cusp"
    readonly property bool crenel: look.shape === "crenel"
    readonly property bool posture: look.shape === "posture"
    // Shapes whose outline is a mask and a frame drawn over it.
    readonly property bool masked: (hud || neon || deco || cusp || crenel || posture) && !root.flat

    signal clicked

    radius: Services.DesktopTheme.radius(root.look, 13, Math.min(width, height))
    topLeftRadius: Services.DesktopTheme.corner(root.look, radius, 0)
    topRightRadius: Services.DesktopTheme.corner(root.look, radius, 1)
    bottomRightRadius: Services.DesktopTheme.corner(root.look, radius, 2)
    bottomLeftRadius: Services.DesktopTheme.corner(root.look, radius, 3)
    color: Services.BarSettings.atom
    // Transparent flat atoms retain their existing no-container design.
    // Already-lit atoms may have a nonzero fill even on a shared strip.
    gradient: pillGlass.active ? pillGlassGradient : null
    border.width: root.flat || root.neon || root.deco || root.cusp || root.crenel || root.posture || root.look.shape === "print" ? 0 : root.look.border || (Services.BarSettings.outline ? 1 : 0)
    border.color: root.look.border ? Services.DesktopTheme.borderColor(root.look) : Services.BarSettings.outlineColor
    // The original theme masks still use exactly the same effect.
    layer.enabled: root.masked || root.monsoonLensActive
    layer.effect: root.monsoonLensActive ? monsoonLensEffect : originalMaskEffect

    Component {
        id: originalMaskEffect
        MultiEffect {
            maskEnabled: true
            maskSource: maskLoader.item
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    Component {
        id: monsoonLensEffect
        MonsoonWaterLens {
            surfaceSize: Qt.vector2d(root.width, root.height)
            lensPosition: 0.32
        }
    }
    implicitHeight: root.vertical ? upright.implicitHeight + 12 : 22
    implicitWidth: root.vertical ? 28
        : root.setWidth > 0 ? root.setWidth
        : root.maxWidth > 0 ? Math.min(root.naturalWidth, root.maxWidth)
        : root.naturalWidth

    function _arg() {
        return typeof root.opensArg === "function" ? root.opensArg() : root.opensArg;
    }

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (!root.opens || root.preview)
                return;
            if (hovered)
                Services.Opening.entered(root.opens, root._arg(), root.monitorName);
            else
                Services.Opening.left(root.opens, root.monitorName);
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.interactive && !root.preview
        onClicked: {
            if (root.opens)
                Services.Opening.clicked(root.opens, root._arg(), root.monitorName);
            else if (root.command)
                proc.running = true;
            root.clicked();
        }
    }

    // On the strip, under the pointer: washed in its text's colour, if it
    // does something.
    Rectangle {
        anchors.fill: parent
        visible: root.flat && root.interactive && !root.preview
        radius: root.radius
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomRightRadius: root.bottomRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        color: hover.hovered ? Services.BarSettings.wash : Colors.withAlpha(Services.BarSettings.wash, 0)

        Behavior on color {
            ColorAnimation {
                duration: 140
            }
        }
    }

    // Monsoon rain beads (Omarchy test branch).
    // Wider capsules only. Flat atoms share the band's own decorations;
    // highly compact glyph buttons are already shaped like little drops.
    Loader {
        id: monsoonBeads
        anchors.fill: parent
        active: pillGlass.active && !root.flat && !root.monsoonLensActive
            && root.width >= 18 && root.height >= 18
            && (root.vertical ? root.height >= 44 : root.width >= 58)
        sourceComponent: MonsoonBeads {
            form: root.vertical ? "upright" : "pill"
            tint: root.color
            strength: root.color.a
        }
    }

    MarqueeText {
        id: label
        anchors.centerIn: parent
        width: Math.max(0, root.width - root.horizontalPadding)
        visible: !root.vertical
        text: root.tintGlyph ? root._tinted : root.text
        textFormat: root.tintGlyph ? Text.StyledText : Text.PlainText
        color: root.textColor
        font.pixelSize: root.fontPixelSize + root.look.sizeDelta
        font.family: root.look.font || defaultFont.font.family
        font.weight: root.look.weight
        font.letterSpacing: root.look.letterSpacing
        font.capitalization: root.look.caps === "small" ? Font.SmallCaps : root.look.caps ? Font.AllUppercase : Font.MixedCase
        mode: Services.BarSettings.overflow
        speed: Services.BarSettings.scrollPxPerSecond
        hovered: hover.hovered || root.forceHover
    }

    // The upright face, on a standing bar.
    Column {
        id: upright
        anchors.centerIn: parent
        visible: root.vertical
        spacing: 1

        StyledText {
            id: vIconText
            width: root.width - 4
            visible: root.vertical && text !== ""
            text: root.vIcon
            // Centred by its ink, not its advance: Nerd Font glyphs such as
            // the Wi-Fi fans draw wider than they advance, and spill right.
            transform: Translate {
                x: root.vertical ? (iconInk.advanceWidth - iconInk.tightBoundingRect.width) / 2 - iconInk.tightBoundingRect.x : 0
            }

            TextMetrics {
                id: iconInk
                font: vIconText.font
                text: root.vertical ? root.vIcon : ""
            }
            horizontalAlignment: Text.AlignHCenter
            // Its glyph's own colour on the strip, as lying.
            color: root.glyphTinted && root.vIcon === root._parts[0] ? Services.BarSettings.glyph : root.textColor
            font.pixelSize: root.vIconSize + root.look.sizeDelta
            font.family: root.look.font || defaultFont.font.family
            font.weight: root.look.weight
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 7
            maximumLineCount: 1
        }

        StyledText {
            width: root.width - 4
            visible: root.vertical && text !== ""
            text: root.vLabel
            horizontalAlignment: Text.AlignHCenter
            color: root.textColor
            font.pixelSize: root.vLabelSize + root.look.sizeDelta
            font.family: root.look.font || defaultFont.font.family
            font.weight: root.look.weight
            font.capitalization: root.look.caps === "small" ? Font.SmallCaps : root.look.caps ? Font.AllUppercase : Font.MixedCase
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 7
            maximumLineCount: 1
        }
    }

    // The shell's default family, to return to when the theme is off.
    Text {
        id: defaultFont
        visible: false
    }

    // Only the theme's own outline and trim are built (one mask, one set of
    // decorations): all of them at once, hidden, came to a dozen shapes per
    // pill, every one re-traced whenever a pill's text changed width.
    Loader {
        id: maskLoader
        anchors.fill: parent
        active: root.masked
        sourceComponent: root.neon ? neonMask : root.deco ? decoMask : root.cusp ? cuspMask : root.crenel ? crenelMask : root.posture ? postureMask : hudMask
    }

    Loader {
        anchors.fill: parent
        active: !root.flat
        sourceComponent: ({
            chamfer: hudTrim,
            neon: neonTrim,
            deco: decoTrim,
            cusp: cuspTrim,
            crenel: crenelTrim,
            posture: postureTrim,
            thorn: thornTrim,
            print: printTrim,
            plate: plateTrim,
            scale: scaleTrim,
            zari: zariTrim,
            lume: lumeTrim
        })[root.look.shape] ?? null
    }

    Component {
        id: hudMask

        HudMask {
            active: true
        }
    }

    Component {
        id: neonMask

        NeonMask {
            active: true
        }
    }

    Component {
        id: decoMask

        DecoMask {
            active: true
            cut: 4
        }
    }

    Component {
        id: cuspMask

        CuspMask {
            active: true
            cut: 6
        }
    }

    Component {
        id: crenelMask

        CrenelMask {
            active: true
            merlon: 7
            depth: 3
        }
    }

    Component {
        id: postureMask

        PostureMask {
            active: true
            taper: 9
        }
    }

    Component {
        id: hudTrim

        Item {
            HudTick {}
        }
    }

    Component {
        id: neonTrim

        Item {
            NeonFrame {
                cut: 7
                fill: "transparent"
                glow: 0
                inset: 1
            }
        }
    }

    Component {
        id: decoTrim

        Item {
            DecoFrame {
                cut: 4
                fill: "transparent"
                stroke: Services.DesktopTheme.borderColor(root.look)
                inset: 1
            }
        }
    }

    Component {
        id: cuspTrim

        Item {
            CuspFrame {
                cut: 6
                fill: "transparent"
                stroke: Services.DesktopTheme.borderColor(root.look)
                inset: 1
            }
        }
    }

    Component {
        id: crenelTrim

        Item {
            CrenelFrame {
                merlon: 7
                depth: 3
                fill: "transparent"
                stroke: Services.DesktopTheme.borderColor(root.look)
            }
        }
    }

    Component {
        id: postureTrim

        Item {
            PostureFrame {
                taper: 9
                fill: "transparent"
                stroke: Services.DesktopTheme.borderColor(root.look)
            }
        }
    }

    // Grimoire: a few thorns growing out of the hairline, above and below
    // (seeded by its width, so each pill grows its own and keeps them).
    Component {
        id: thornTrim

        Item {
            Repeater {
                model: [-1, 1]

                Thorns {
                    required property int modelData
                    x: root.radius + 2
                    y: modelData < 0 ? 0 : root.height
                    width: root.width - 2 * root.radius - 4
                    dir: modelData
                    pitch: 34
                    size: 4.4
                    seed: Math.round(root.width) * 0.37 + (modelData < 0 ? 0 : 11)
                    color: Colors.withAlpha(Services.DesktopTheme.accent, 0.78)
                }
            }
        }
    }

    // Broadsheet: a thin rule above, a heavy one below.
    Component {
        id: printTrim

        Item {
            Rectangle {
                width: parent.width
                height: 1
                color: Services.DesktopTheme.borderColor(root.look)
            }

            Rectangle {
                y: parent.height - height
                width: parent.width
                height: 2
                color: Services.DesktopTheme.borderColor(root.look)
            }
        }
    }

    // Wasteland: bolted on at both ends.
    Component {
        id: plateTrim

        Item {
            Repeater {
                model: 2

                Rivet {
                    required property int index
                    size: 5
                    x: index === 0 ? 3 : root.width - width - 3
                    y: (root.height - height) / 2
                }
            }
        }
    }

    // Observatory: graduated along the foot.
    Component {
        id: scaleTrim

        Item {
            ScaleTicks {
                x: 5
                y: root.height - height - 1
                width: root.width - 10
                height: 4
                up: true
                step: 4
                major: 5
                minorLength: 1.5
                majorLength: 3.5
                color: Services.DesktopTheme.borderColor(root.look)
                opacity: 0.8
            }
        }
    }

    // Devaloka: a temple border along the foot.
    Component {
        id: zariTrim

        Item {
            TempleBorder {
                x: root.radius
                y: root.height - height - 1
                width: root.width - 2 * root.radius
                height: 3.5
                step: 5
                rule: 0
                color: Services.DesktopTheme.borderColor(root.look)
            }
        }
    }

    // Abyss: a strip of light along the foot, as under a backlit key.
    Component {
        id: lumeTrim

        Item {
            Item {
                x: root.radius
                y: root.height - 5
                width: root.width - 2 * root.radius
                height: 4

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -1
                    radius: 3
                    color: Colors.withAlpha(Services.DesktopTheme.accent2, 0.16)
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: 2
                    radius: 1
                    color: Colors.withAlpha(Services.DesktopTheme.accent2, 0.85)
                }
            }
        }
    }

    Process {
        id: proc
        command: root.command ?? []
    }
}
