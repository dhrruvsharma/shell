import QtQuick
import qs.modules.customizer

// Part of the clipboard's scroll as shaders/scroll.frag draws it, in the
// theme's make (ScrollStyle): the sheet (`part` 0), or a rod or the wound
// roll (`part` 1). `tiles` are the textures it's drawn from.
ShaderEffect {
    required property ScrollTiles tiles

    property real part: 0
    readonly property real itemWidth: width
    readonly property real itemHeight: height
    // How far the paper has run off the roll, px.
    property real run: 0

    readonly property color paper: BookStyle.paper
    readonly property color shade: BookStyle.shade
    readonly property color ink: BookStyle.ink
    readonly property real grain: BookStyle.b.grain ?? 0.4
    readonly property real fibres: BookStyle.b.fibres ?? 0.3
    readonly property real age: BookStyle.b.age ?? 0
    readonly property real mount: ScrollStyle.make.mount
    readonly property real holes: ScrollStyle.make.holes ? 1 : 0
    readonly property real deckle: ScrollStyle.make.deckle ?? 0
    property real band: 0

    readonly property color clothA: ScrollStyle.clothA
    readonly property color clothB: ScrollStyle.clothB
    readonly property color clothC: ScrollStyle.clothC
    readonly property size clothSize: tiles.clothSize
    readonly property size printSize: tiles.printSize
    readonly property var clothTile: tiles.clothTile
    readonly property var printTile: tiles.printTile
    readonly property var noiseTile: tiles.noiseTile
    readonly property var knobTile: tiles.knobTile

    property real bodyR: 0
    property real bodyInset: 0
    property real coreR: 7
    readonly property real knobR: ScrollStyle.make.knobR
    readonly property real knobLen: ScrollStyle.make.knobLen
    readonly property real knob: ScrollStyle.make.knob
    readonly property color rodA: ScrollStyle.rodA
    readonly property color rodB: ScrollStyle.rodB
    readonly property vector4d rodGrain: ScrollStyle.rodGrain
    readonly property color knobA: ScrollStyle.knobTone
    readonly property real gloss: ScrollStyle.make.gloss
    readonly property real glow: ScrollStyle.make.glow ?? 0

    fragmentShader: Qt.resolvedUrl("../../shaders/scroll.frag.qsb")
}
