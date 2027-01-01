import QtQuick
import qs.colors
import qs.components
import qs.modules.customizer

// A slip of paper pasted on the cloth at the head of the scroll, to write
// in what to look for. The keyboard's always here; the arrows go to the
// entries (see ClipboardScroll). At its end, what clears it or, with
// nothing written, empties the history, on a second click. Among the GIFs
// it takes their key too: a button there asks for it, and the bin forgets it.
Item {
    id: slip

    property alias text: input.text
    property string hint: ""
    property bool wipes: false
    // What's asked before it does.
    property string wipeWord: ""
    // A button to change the key, and the key being written: in dots.
    property bool offersKey: false
    property bool secret: false
    // Asked once: another click means it.
    property bool sure: false

    signal pressed(var event)
    signal wiped
    signal keyAsked

    function focusInput() {
        input.forceActiveFocus();
    }

    onWipesChanged: slip.sure = false
    // (It's something else that'd be wiped now.)
    onWipeWordChanged: slip.sure = false
    onTextChanged: slip.sure = false

    height: 32

    Timer {
        running: slip.sure
        interval: 2600
        onTriggered: slip.sure = false
    }

    // The paper, and its shadow on the cloth.
    Rectangle {
        x: 1
        y: 2
        width: parent.width
        height: parent.height
        radius: sheet.radius
        color: "#000000"
        opacity: 0.28
    }
    Rectangle {
        id: sheet
        anchors.fill: parent
        radius: Math.min(BookStyle.b.radius ?? 0, 8)
        color: BookStyle.paper
        border.width: 1
        border.color: slip.sure ? ScrollStyle.warn : input.activeFocus ? Colors.withAlpha(BookStyle.accent, 0.75) : BookStyle.line

        Behavior on border.color {
            ColorAnimation {
                duration: 180
            }
        }
    }

    MaterialIcon {
        id: glass
        x: 9
        anchors.verticalCenter: parent.verticalCenter
        text: slip.secret ? "󰌆" : "󰍉"
        font.pixelSize: 16
        color: BookStyle.accent
        opacity: input.activeFocus ? 0.9 : 0.5
    }

    TextInput {
        id: input
        anchors.left: glass.right
        anchors.leftMargin: 7
        anchors.right: ends.left
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        focus: true
        color: BookStyle.ink
        selectionColor: Colors.withAlpha(BookStyle.accent, 0.35)
        selectedTextColor: BookStyle.ink
        font.family: BookStyle.body
        font.pixelSize: BookStyle.bodySize + 1
        selectByMouse: true
        echoMode: slip.secret ? TextInput.Password : TextInput.Normal
        cursorDelegate: Rectangle {
            id: caret
            width: 1.5
            color: BookStyle.accent
            visible: input.cursorVisible
        }
        Keys.onPressed: event => slip.pressed(event)

        Text {
            x: 3
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 3
            visible: input.text === "" && input.preeditText === ""
            text: slip.hint
            textFormat: Text.PlainText
            font: input.font
            color: BookStyle.inkFaint
            elide: Text.ElideRight
        }
    }

    // Clear, or wipe.
    Item {
        id: ends
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        width: !slip.wipes && !slip.offersKey && input.text === "" ? 6 : slip.sure ? asked.width : 28

        Behavior on width {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutCubic
            }
        }

        MaterialIcon {
            anchors.centerIn: parent
            visible: input.text !== "" || slip.offersKey || slip.wipes && !slip.sure
            text: input.text !== "" ? "󰅖" : slip.offersKey ? "󰌆" : "󰩺"
            font.pixelSize: input.text !== "" ? 14 : 16
            color: !area.containsMouse ? BookStyle.inkFaint : input.text !== "" || slip.offersKey ? BookStyle.ink : ScrollStyle.warn

            Behavior on color {
                ColorAnimation {
                    duration: 120
                }
            }
        }

        Rectangle {
            id: asked
            visible: slip.sure
            anchors.right: parent.right
            anchors.rightMargin: 0
            height: parent.height
            width: sureText.implicitWidth + 22
            topRightRadius: sheet.radius
            bottomRightRadius: sheet.radius
            color: ScrollStyle.warn

            BookText {
                id: sureText
                anchors.centerIn: parent
                text: slip.wipeWord
                font.family: BookStyle.ui
                font.pixelSize: BookStyle.bodySize - 1
                font.weight: Font.DemiBold
                color: BookStyle.inkOn(ScrollStyle.warn)
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            enabled: input.text !== "" || slip.wipes || slip.offersKey
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (input.text !== "") {
                    input.text = "";
                } else if (slip.offersKey) {
                    slip.keyAsked();
                } else if (slip.sure) {
                    slip.sure = false;
                    slip.wiped();
                } else {
                    slip.sure = true;
                }
                input.forceActiveFocus();
            }
        }
    }
}
