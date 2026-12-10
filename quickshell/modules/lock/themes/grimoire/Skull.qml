import QtQuick

// An engraved skull, front on (shaders/skull.frag): bone hatched and
// outlined in ink, with a witchfire in each socket as `glow` rises. Drawn
// 100 wide by 120 tall at its natural size; any size keeps its lines.
ShaderEffect {
    id: skull

    property real glow: 0
    // Px between the hatching's lines, and how thick the ink is at least
    // (screen px per item px: set it when drawn scaled down).
    property real hatch: 3.4
    property real lineScale: 1
    property real worn: 0.5
    property color boneColor: Hex.boneLight
    property color inkColor: Hex.ink
    property color fireColor: Hex.witchfire

    readonly property real itemWidth: width
    readonly property real itemHeight: height

    implicitWidth: 100
    implicitHeight: 120
    fragmentShader: Qt.resolvedUrl("../../../../shaders/skull.frag.qsb")
}
