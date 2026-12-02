import QtQuick 2.9
import "."

Item {
    id: editor
    property Item backgroundItem
    property string originalName
    readonly property string value: field.text.trim() || originalName
    signal finished(bool save)

    function begin(label, limit) {
        originalName = label; field.maximumLength = limit; field.clear();
        field.forceActiveFocus();
        showKeyboard.restart();
    }
    Timer { id: showKeyboard; interval: 0; onTriggered: if (field.activeFocus) Qt.inputMethod.show() }
    MaterialBlur { anchors.fill: parent; scene: editor.backgroundItem; contrast: 0.48; lift: 0.045; chroma: 0.68 }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: if (mouse.button === Qt.RightButton) editor.finished(false) }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.30; spacing: 34
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 690; height: 78; radius: height / 2
            color: field.activeFocus ? '#c82c3544' : '#a8222b39'
            Text {
                anchors.fill: field
                visible: !field.text.length && !field.preeditText.length
                text: editor.originalName; color: '#b7c0cb'
                font: field.font; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
            }
            TextInput {
                id: field
                anchors.fill: parent; anchors.leftMargin: 30; anchors.rightMargin: 30
                verticalAlignment: TextInput.AlignVCenter; horizontalAlignment: TextInput.AlignLeft
                color: '#f5f7fb'; selectionColor: '#6984a3'; selectedTextColor: 'white'
                font.family: Style.face(text || editor.originalName); font.pixelSize: 49; font.weight: Font.Medium; clip: true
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
            width: Math.max(148, caption.implicitWidth + 58); height: 60; radius: height / 2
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
