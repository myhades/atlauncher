import QtQuick 2.9
import "."

Item {
    id: editor
    property Item backgroundItem
    property bool lightAppearance: false
    property var backKeys: []
    property string heading: ''
    property string subtitle: ''
    readonly property alias value: field.text
    signal accepted()

    function begin(label, limit) {
        field.maximumLength = limit;
        field.text = label;
        field.cursorPosition = field.length;
        field.forceActiveFocus();
        showKeyboard.restart();
    }
    Timer { id: showKeyboard; interval: 0; onTriggered: if (field.activeFocus) Qt.inputMethod.show() }
    MaterialBlur { anchors.fill: parent; scene: editor.backgroundItem; contrast: 0.48; lift: editor.lightAppearance ? 0.36 : 0.045; chroma: 0.68 }
    MouseArea {
        anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: if (mouse.button === Qt.RightButton) editor.accepted()
    }
    Column {
        id: caption
        visible: !!editor.heading
        y: 150; width: 1160; spacing: 12
        anchors.horizontalCenter: parent.horizontalCenter
        Text {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
            text: editor.heading; color: editor.lightAppearance ? '#222222' : '#f1f2f5'
            font.family: Style.face(text); font.pixelSize: 50; font.weight: Font.DemiBold
        }
        Text {
            width: parent.width; visible: !!text
            horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
            text: editor.subtitle; color: editor.lightAppearance ? '#474748' : '#c2c5cc'
            font.family: Style.face(text); font.pixelSize: 30; font.weight: Font.Medium
        }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: caption.visible ? Math.max(parent.height * 0.30, caption.y + caption.height + 92) : parent.height * 0.30
        width: caption.visible ? 880 : 690; height: 78; radius: height / 2
        color: editor.lightAppearance ? Qt.rgba(1, 1, 1, 0.38) : Qt.rgba(0, 0, 0, 0.30)
        TextInput {
            id: field
            anchors.fill: parent; anchors.leftMargin: 30; anchors.rightMargin: 30
            verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignLeft
            color: editor.lightAppearance ? '#333333' : Qt.rgba(1, 1, 1, 0.62); selectionColor: '#697788'; selectedTextColor: 'white'
            font.family: Style.face(text); font.pixelSize: 49; font.weight: Font.Medium; clip: true
            selectByMouse: true; activeFocusOnPress: true
            Accessible.name: editor.heading
            Accessible.description: editor.subtitle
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
