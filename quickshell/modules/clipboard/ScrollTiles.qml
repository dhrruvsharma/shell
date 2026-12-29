import QtQuick

// The textures the scroll is drawn from (files/scroll, drawn by
// scripts/bake-scroll-tiles.py): the theme's cloth and what's printed on its
// paper, both two pixels to one on screen, the paper's noise, and the
// finials' profiles.
Item {
    id: tiles

    readonly property Item clothTile: cloth
    readonly property Item printTile: printed
    readonly property Item noiseTile: grain
    readonly property Item knobTile: knobs
    readonly property size clothSize: Qt.size(Math.max(1, cloth.implicitWidth / 2), Math.max(1, cloth.implicitHeight / 2))
    readonly property size printSize: Qt.size(Math.max(1, printed.implicitWidth / 2), Math.max(1, printed.implicitHeight / 2))

    visible: false

    Image {
        id: cloth
        source: Qt.resolvedUrl("../../files/scroll/cloth-" + ScrollStyle.make.weave + ".png")
    }
    Image {
        id: printed
        source: Qt.resolvedUrl("../../files/scroll/print-" + ScrollStyle.prints + ".png")
    }
    Image {
        id: grain
        source: Qt.resolvedUrl("../../files/scroll/paper.png")
    }
    Image {
        id: knobs
        source: Qt.resolvedUrl("../../files/scroll/knobs.png")
    }
}
