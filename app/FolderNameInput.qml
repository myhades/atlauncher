import QtQuick 2.9
import "."

Item {
    id: editor
    property Item backgroundItem
    property alias value: field.text
    signal finished(bool save)

    function begin(label, limit) {
        field.maximumLength = limit; field.text = label;
        field.forceActiveFocus(); field.selectAll();
        showKeyboard.restart();
    }
    Timer { id: showKeyboard; interval: 0; onTriggered: if (field.activeFocus) Qt.inputMethod.show() }
    FolderBackdrop { anchors.fill: parent; scene: editor.backgroundItem; veil: '#9a151b27' }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: if (mouse.button === Qt.RightButton) editor.finished(false) }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.23; spacing: 24
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Ui.text('Rename Folder'); color: '#dae1eb'
            font.family: Style.face(text); font.pixelSize: 29; font.weight: Font.Medium
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 780; height: 90; radius: 21
            color: field.activeFocus ? '#df344257' : '#bf252e3c'
            border.width: field.activeFocus ? 3 : 1
            border.color: field.activeFocus ? '#c9d9e9' : '#536376'
            TextInput {
                id: field
                anchors.fill: parent; anchors.leftMargin: 30; anchors.rightMargin: 30
                verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignHCenter
                color: '#f5f7fb'; selectionColor: '#6984a3'; selectedTextColor: 'white'
                font.family: Style.face(text); font.pixelSize: 41; clip: true
                selectByMouse: true; activeFocusOnPress: true
                onAccepted: if (!inputMethodComposing) editor.finished(true)
                Keys.onPressed: {
                    if (inputMethodComposing) { event.accepted = false; return; }
                    if (event.key === Qt.Key_Down) {
                        Qt.inputMethod.hide(); done.forceActiveFocus(); event.accepted = true;
                    } else if (event.key === Qt.Key_Select) {
                        Qt.inputMethod.show(); event.accepted = true;
                    } else event.accepted = false;
                }
            }
        }
        Rectangle {
            id: done
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(148, caption.implicitWidth + 58); height: 60; radius: 30
            color: activeFocus ? '#e1eaf2' : '#b3313d4b'
            Text {
                id: caption; anchors.centerIn: parent; text: Ui.text('Done')
                color: done.activeFocus ? '#202c3c' : '#edf2f8'; font.family: Style.face(text); font.pixelSize: 29
            }
            MouseArea { anchors.fill: parent; onClicked: editor.finished(true) }
            Keys.onPressed: {
                if (event.key === Qt.Key_Up) { field.forceActiveFocus(); Qt.inputMethod.show(); }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Select)
                    editor.finished(true);
                else { event.accepted = false; return; }
                event.accepted = true;
            }
        }
    }
}
