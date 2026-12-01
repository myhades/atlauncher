import QtQuick 2.9
import "."

Item {
    id: dialog
    property var pendingApp: null
    property string appTitle: ""
    property bool shown: false
    property int choice: 0
    readonly property bool active: !!pendingApp || veil.opacity > 0 || panel.opacity > 0
    signal confirmed(var targetApp)
    visible: active

    function prepare(app) {
        settle.stop();
        pendingApp = app;
        appTitle = app.name;
        choice = 0;
    }
    function present() {
        // The context menu calls this only once it has actually faded out.
        if (pendingApp && !shown && !settle.running) settle.start();
    }
    function dismiss(remove) {
        var target = pendingApp;
        var accepted = shown && remove && choice === 1;
        settle.stop();
        shown = false;
        pendingApp = null;
        if (accepted && target) confirmed(target);
    }
    Timer { id: settle; interval: 210; onTriggered: if (dialog.pendingApp) dialog.shown = true }

    Rectangle {
        id: veil
        anchors.fill: parent
        color: "#0c1017"
        opacity: dialog.pendingApp ? 0.42 : 0
        Behavior on opacity { NumberAnimation { duration: 295; easing.type: Easing.InOutSine } }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: if (mouse.button === Qt.RightButton) dialog.dismiss(false)
        onWheel: wheel.accepted = true
    }

    Rectangle {
        id: panel
        anchors.centerIn: parent
        width: 608
        height: content.height + 64
        radius: 32
        color: "#f22a2d35"
        border.color: "#52737983"
        opacity: dialog.shown ? 1 : 0
        scale: 0.94 + 0.06 * opacity
        transformOrigin: Item.Center
        Behavior on opacity { NumberAnimation { duration: 215; easing.type: Easing.OutCubic } }
        Column {
            id: content
            x: 32; y: 32; width: parent.width - 64
            spacing: 18
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                font.family: Style.font; font.pixelSize: 32; font.weight: Font.DemiBold
                color: "white"; text: "Delete “" + dialog.appTitle + "”?"; textFormat: Text.PlainText
                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                font.family: Style.font; font.pixelSize: 24
                color: "#d1d3da"; text: "This also removes the app’s data from this TV."
                wrapMode: Text.Wrap
            }
            Row {
                width: parent.width; spacing: 16; topPadding: 12
                Repeater {
                    model: ["Cancel", "Delete"]
                    delegate: Rectangle {
                        readonly property bool destructive: index === 1
                        readonly property bool focused: dialog.choice === index
                        width: (content.width - 16) / 2; height: 66; radius: 22
                        color: destructive ? (focused ? "#ff4245" : "#694047") : (focused ? "#ffffff" : "#525661")
                        Text {
                            anchors.centerIn: parent; text: modelData
                            font.family: Style.font; font.pixelSize: 26; font.weight: Font.Medium
                            color: parent.destructive ? (parent.focused ? "white" : "#ff9c9e") : (parent.focused ? "#20232b" : "white")
                        }
                        MouseArea {
                            anchors.fill: parent; enabled: dialog.shown; hoverEnabled: true
                            onPositionChanged: dialog.choice = index
                            onClicked: { dialog.choice = index; dialog.dismiss(index === 1); }
                        }
                    }
                }
            }
        }
    }
}
