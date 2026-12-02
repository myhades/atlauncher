import QtQuick 2.9
import "."

Rectangle {
    id: dialog
    color: systemEntry ? "transparent" : "#ed1c2029"
    visible: false
    property var backKeys: []
    property bool systemEntry: false
    property bool departing: false
    property Item backgroundItem
    property string heading
    property var commit
    property int row: 0
    property int column: 0
    property bool uppercase: false
    property bool composing: false
    readonly property string letters: Ui.language === "de" ? "abcdefghijklmnopqrstuvwxyzäöüß" : "abcdefghijklmnopqrstuvwxyz"
    readonly property var rows: [
        letters.split("").map(function (letter) { return uppercase ? (letter === "ß" ? "ẞ" : letter.toUpperCase()) : letter; }),
        "0123456789-.,!?".split(""),
        ["Case", "Space", "Delete", "Keyboard", "Done"]
    ]
    signal closed()

    function edit(title, label, limit, callback, nativeKeyboard) {
        renameFade.stop(); departing = false; systemEntry = !!nativeKeyboard;
        heading = title; commit = callback; field.maximumLength = limit; field.text = label;
        row = 0; column = 0; uppercase = false; composing = false; visible = true;
        if (systemEntry) {
            folderEditor.opacity = 0;
            folderEditor.item.begin(label, limit);
            renameFade.travel(0, 1, openFade, 0, 0);
        }
        else { dialog.forceActiveFocus(); field.selectAll(); }
    }
    function finish(save) {
        if (!visible || departing) return;
        departing = true;
        var callback = commit;
        if (systemEntry && save) Qt.inputMethod.commit();
        var value = systemEntry ? folderEditor.item.value : field.text;
        commit = null; composing = false; Qt.inputMethod.hide();
        if (save && callback) callback(value.trim());
        if (systemEntry) {
            forceActiveFocus();
            renameFade.travel(folderEditor.opacity, 0, closeFade, 0, 0);
        } else completeClose();
    }
    function completeClose() {
        visible = false; departing = false; closed();
    }
    readonly property var openFade: [[0,0],[30,.10],[94,.5],[257,.90],[335,1]]
    readonly property var closeFade: [[0,0],[45,.10],[145,.5],[367,.90],[460,1]]
    FolderTransition {
        id: renameFade
        onValueChanged: folderEditor.opacity = value
        onFinished: if (dialog.departing) dialog.completeClose()
    }
    function insertText(value) {
        var position = field.selectionStart;
        field.remove(position, field.selectionEnd);
        field.insert(position, value);
    }
    function erase() {
        if (field.selectedText.length) field.remove(field.selectionStart, field.selectionEnd);
        else field.remove(Math.max(0, field.cursorPosition - 1), field.cursorPosition);
    }
    function activate() {
        var key = rows[row][column];
        if (key === "Done") finish(true);
        else if (key === "Case") uppercase = !uppercase;
        else if (key === "Space") insertText(" ");
        else if (key === "Delete") erase();
        else if (key === "Keyboard") {
            composing = true; field.forceActiveFocus(); Qt.inputMethod.show();
        } else insertText(key);
    }
    Connections {
        target: Qt.inputMethod
        onVisibleChanged: if (!Qt.inputMethod.visible && dialog.visible && !dialog.departing &&
                              (dialog.systemEntry || dialog.composing)) returnToKeys.restart()
    }
    Timer {
        id: returnToKeys
        interval: 0
        onTriggered: {
            if (!dialog.visible || dialog.departing || Qt.inputMethod.visible) return;
            if (dialog.systemEntry) { dialog.finish(true); return; }
            if (!dialog.composing) return;
            // Let the system commit the last character before moving focus back to the remote layout.
            dialog.composing = false;
            dialog.forceActiveFocus();
        }
    }
    function moveRow(delta) {
        var fraction = column / (rows[row].length - 1);
        row = Math.max(0, Math.min(rows.length - 1, row + delta));
        column = Math.round(fraction * (rows[row].length - 1));
    }
    Keys.onPressed: {
        if (departing) { event.accepted = true; return; }
        var k = event.key;
        if (k === Qt.Key_Escape || k === Qt.Key_Back || backKeys.indexOf(k) >= 0) finish(systemEntry);
        else if (systemEntry || composing) { event.accepted = false; return; }
        else if (k === Qt.Key_Up || k === Qt.Key_Down) moveRow(k === Qt.Key_Up ? -1 : 1);
        else if (k === Qt.Key_Left || k === Qt.Key_Right)
            column = Math.max(0, Math.min(rows[row].length - 1, column + (k === Qt.Key_Left ? -1 : 1)));
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Select) {
            if (!event.isAutoRepeat) activate();
        } else if (k === Qt.Key_Backspace) erase();
        else if (event.text && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
            insertText(event.text);
        event.accepted = true;
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.RightButton; onClicked: dialog.finish(dialog.systemEntry) }
    Loader {
        id: folderEditor
        layer.enabled: renameFade.running
        enabled: !dialog.departing
        anchors.fill: parent; active: dialog.visible && dialog.systemEntry
        sourceComponent: FolderNameInput {
            backgroundItem: dialog.backgroundItem
            backKeys: dialog.backKeys
            onAccepted: dialog.finish(true)
        }
    }
    Column {
        visible: !dialog.systemEntry
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.22; spacing: 32
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Ui.text(dialog.heading); color: "white"; font.family: Style.face(text); font.pixelSize: 42 }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 820; height: 84; radius: 14; color: "#343c49"
            TextInput {
                id: field
                anchors.fill: parent; anchors.margins: 16
                color: "white"; font.family: Style.face(text); font.pixelSize: 38
                horizontalAlignment: TextInput.AlignHCenter; clip: true
                activeFocusOnPress: false; selectByMouse: false; persistentSelection: true
                onAccepted: dialog.finish(true)
            }
        }
        Repeater {
            model: dialog.rows.length
            Row {
                id: strip
                property int line: index
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 5
                Repeater {
                    model: dialog.rows[strip.line]
                    Rectangle {
                        property bool selected: dialog.row === strip.line && dialog.column === index
                        width: strip.line === 2 ? 152 : 53; height: 62; radius: 12
                        color: selected ? "#edf3ff" : "#323945"
                        Text { anchors.centerIn: parent; text: strip.line === 2 ? Ui.text(modelData === "Delete" ? "Erase" : modelData) : modelData; font.family: Style.face(text); color: parent.selected ? "#182437" : "white"; font.pixelSize: 26 }
                        MouseArea { anchors.fill: parent; onClicked: { dialog.row = strip.line; dialog.column = index; dialog.activate(); } }
                    }
                }
            }
        }
    }
}
