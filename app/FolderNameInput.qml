import QtQuick 2.9
import "."

Item {
    id: editor
    property Item backgroundItem
    property var backKeys: []
    property string originalName
    readonly property string value: field.text.trim() || originalName
    signal accepted()

    function begin(label, limit) {
        originalName = label;
        field.maximumLength = limit;
        field.text = label;
        field.cursorPosition = field.length;
        field.forceActiveFocus();
        showKeyboard.restart();
    }
    Timer { id: showKeyboard; interval: 0; onTriggered: if (field.activeFocus) Qt.inputMethod.show() }
    MaterialBlur { anchors.fill: parent; scene: editor.backgroundItem; contrast: 0.48; lift: 0.045; chroma: 0.68 }
    MouseArea {
        anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: if (mouse.button === Qt.RightButton) editor.accepted()
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.30
        width: 690; height: 78; radius: height / 2
        color: Qt.rgba(0, 0, 0, 0.30)
        TextInput {
            id: field
            anchors.fill: parent; anchors.leftMargin: 30; anchors.rightMargin: 30
            verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignLeft
            color: Qt.rgba(1, 1, 1, 0.62); selectionColor: '#697788'; selectedTextColor: 'white'
            font.family: Style.face(text); font.pixelSize: 49; font.weight: Font.Medium; clip: true
            selectByMouse: true; activeFocusOnPress: true
            EnterKey.type: Qt.EnterKeyDone
            onAccepted: if (!inputMethodComposing) editor.accepted()
            Keys.onPressed: {
                if (event.key === Qt.Key_Escape || event.key === Qt.Key_Back || editor.backKeys.indexOf(event.key) >= 0) {
                    editor.accepted(); event.accepted = true;
                } else if (event.key === Qt.Key_Select && !inputMethodComposing) {
                    Qt.inputMethod.show(); event.accepted = true;
                } else event.accepted = false;
            }
        }
    }
}
