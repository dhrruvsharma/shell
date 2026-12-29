import QtQuick

// Moves `view` (a ListView or GridView) smoothly: by a turn of the wheel, or
// to bring an entry into it.
Item {
    id: glide

    required property Flickable view
    readonly property real topY: glide.view.originY
    readonly property real footY: Math.max(glide.topY, glide.view.originY + glide.view.contentHeight - glide.view.height)

    function to(y) {
        const goal = Math.max(glide.topY, Math.min(glide.footY, y));
        if (Math.abs(goal - glide.view.contentY) < 0.5 && !move.running)
            return;
        move.stop();
        move.to = goal;
        move.start();
    }

    function by(d) {
        glide.to((move.running ? move.to : glide.view.contentY) + d);
    }

    function jump(y) {
        move.stop();
        glide.view.contentY = y;
    }

    function reveal(index) {
        const from = glide.view.contentY;
        move.stop();
        glide.view.positionViewAtIndex(index, ListView.Contain);
        const y = glide.view.contentY;
        glide.view.contentY = from;
        glide.to(y);
    }

    NumberAnimation {
        id: move
        target: glide.view
        property: "contentY"
        duration: 230
        easing.type: Easing.OutCubic
    }

    WheelHandler {
        parent: glide.view
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            // A touchpad says how far to go; a wheel only that it's clicked.
            if (event.pixelDelta.y !== 0)
                glide.jump(Math.max(glide.topY, Math.min(glide.footY, glide.view.contentY - event.pixelDelta.y)));
            else
                glide.by(-event.angleDelta.y / 120 * 104);
        }
    }
}
