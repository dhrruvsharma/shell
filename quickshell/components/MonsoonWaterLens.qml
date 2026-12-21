pragma ComponentBehavior: Bound
import QtQuick

// Monsoon water lens (Omarchy test branch).
// Item.layer provides the source texture. No screen capture or pointer
// handler: the shader remaps only the capsule's own rendered pixels.
ShaderEffect {
    property variant source
    property vector2d surfaceSize: Qt.vector2d(width, height)
    property real lensPosition: 0.34

    fragmentShader: Qt.resolvedUrl("monsoon-water-lens.frag.qsb")
}
