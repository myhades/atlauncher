import QtQuick 2.9
import QtGraphicalEffects 1.0
import "."

Item {
    id: grid
    property var backgroundItem
    property bool shown: false
    property bool membersFocused: false
    readonly property bool blocking: shown || expansion > 0
    property string folderId: ''
    property var folder
    property int selected: 0
    readonly property int columns: 4
    readonly property var members: folder ? folder.members : []
    signal launchMember(var member)
    signal renameRequested()
    signal manageRequested()
    property point origin
    function open(item, point) {
        origin = point || Qt.point(width / 2, height / 2);
        folderId = item.id; selected = 0; shown = true;
    }
    function activate() {
        if (selected < 0) renameRequested();
        else if (members[selected]) launchMember(members[selected]);
    }
    function manage() { if (folder) manageRequested(); }
    function navigate(key) {
        var i = selected;
        if (key === Qt.Key_Up) selected = i < columns ? -1 : i - columns;
        else if (key === Qt.Key_Down && i < 0) selected = 0;
        else if (key === Qt.Key_Down && Math.floor(i / columns) < Math.floor((members.length - 1) / columns))
            selected = Math.min(i + columns, members.length - 1);
        else if (key === Qt.Key_Left && i > 0 && i % columns > 0) selected--;
        else if (key === Qt.Key_Right && i >= 0 && i % columns < columns - 1 && i + 1 < members.length) selected++;
    }
    onMembersChanged: {
        if (shown && !members.length) shown = false;
        if (members.length && selected >= members.length) selected = members.length - 1;
    }
    property real expansion: 0
    onShownChanged: {
        motion.stop();
        defocus.duration = !shown && membersFocused ? 160 : 0;
        membersFocused = false;
        expand.to = shown ? 1 : 0;
        expand.duration = (shown ? 420 : 380) * Math.abs(expand.to - expansion);
        expand.easing.bezierCurve = shown ? [0.2,0.54,0.29,1,1,1] : [0.28,0.16,0.24,1,1,1];
        settle.duration = shown ? 190 : 0;
        motion.start();
    }
    SequentialAnimation {
        id: motion
        PauseAnimation { id: defocus }
        NumberAnimation { id: expand; target: grid; property: "expansion"; easing.type: Easing.Bezier }
        PauseAnimation { id: settle }
        ScriptAction { script: grid.membersFocused = grid.shown }
    }
    visible: blocking
    Loader {
        anchors.fill: parent; active: grid.visible
        opacity: grid.expansion
        sourceComponent: Component { FastBlur { source: grid.backgroundItem; radius: 46; cached: false } }
    }
    Rectangle { anchors.fill: parent; color: '#55212833'; opacity: grid.expansion }
    MouseArea {
        anchors.fill: parent; onClicked: grid.shown = false
        onWheel: { if (grid.membersFocused) grid.navigate(wheel.angleDelta.y < 0 ? Qt.Key_Down : Qt.Key_Up); wheel.accepted = true; }
    }
    Rectangle {
        id: panel
        width: 1240; height: 738; radius: 40; color: '#93444c59'
        border.width: 1; border.color: '#45ffffff'
        scale: 0.235 + 0.765 * grid.expansion
        opacity: Math.min(1, grid.expansion * 5)
        transformOrigin: Item.Center
        x: grid.origin.x + (grid.width / 2 - grid.origin.x) * grid.expansion - width / 2
        y: grid.origin.y + (grid.height / 2 - grid.origin.y) * grid.expansion - height / 2
        MouseArea { anchors.fill: parent }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; y: -96; width: Math.min(1120, heading.implicitWidth + 52); height: 72; radius: 17
            color: grid.membersFocused && grid.selected < 0 ? '#eceff3' : 'transparent'
            Text {
                id: heading; anchors.centerIn: parent; width: Math.min(1060, implicitWidth)
                text: grid.folder ? grid.folder.name : ''; elide: Text.ElideRight
                color: grid.membersFocused && grid.selected < 0 ? '#20252a' : 'white'
                font.family: Style.face(text); font.weight: Font.DemiBold; font.pixelSize: 44
            }
            MouseArea { anchors.fill: parent; enabled: grid.membersFocused; onClicked: grid.renameRequested() }
        }
        Item {
            x: 16; y: 32; width: parent.width - 32; height: parent.height - 48; clip: true
            Item {
                width: parent.width
                y: 22 - Math.max(0, Math.floor(grid.selected / grid.columns) - 2) * 214
                Behavior on y { NumberAnimation { duration: 160 } }
                Repeater {
                    model: grid.members
                    delegate: Tile {
                        labelWidth: 308
                        app: modelData; x: 38 + (index % grid.columns) * 286; y: Math.floor(index / grid.columns) * 214
                        focused: grid.membersFocused && grid.selected === index; inGrid: true
                        MouseArea {
                            anchors.fill: parent; enabled: grid.membersFocused; hoverEnabled: true
                            property point last: Qt.point(-1, -1)
                            onEntered: last = mapToItem(null, mouseX, mouseY)
                            onPositionChanged: {
                                var point = mapToItem(null, mouse.x, mouse.y);
                                if (last.x >= 0 && (last.x !== point.x || last.y !== point.y)) grid.selected = index;
                                last = point;
                            }
                            onExited: last = Qt.point(-1, -1)
                            onClicked: { grid.selected = index; grid.activate(); }
                            onPressAndHold: { grid.selected = index; grid.manage(); }
                        }
                    }
                }
            }
        }
    }
}
