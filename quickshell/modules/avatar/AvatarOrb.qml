import QtQuick
import QtQuick.Effects
import qs.colors

// A picture cut to a circle, with a wash standing in until it loads.
Item {
    id: orb

    property string source: ""
    // Decoded size (about twice the largest size it's drawn at).
    property int pixelSize: 128
    readonly property bool ready: img.status === Image.Ready

    Rectangle {
        id: mask
        anchors.fill: parent
        radius: width / 2
        visible: false
        layer.enabled: true
    }

    Image {
        id: img
        anchors.fill: parent
        source: orb.source
        sourceSize: Qt.size(orb.pixelSize, orb.pixelSize)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
        mipmap: true
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: img
        visible: orb.ready
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        visible: !orb.ready
        color: Colors.surface_container_highest
    }
}
