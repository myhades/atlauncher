import QtQuick 2.9
import QtGraphicalEffects 1.0
import "."

Item {
    id: grid
    property var backgroundItem
    property bool shown: false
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
    opacity: shown ? 1 : 0
    visible: opacity > 0
    enabled: shown
    Behavior on opacity { NumberAnimation { duration: 285; easing.type: Easing.InOutQuad } }
    Loader {
        anchors.fill: parent; active: grid.visible
        sourceComponent: Component { FastBlur { source: grid.backgroundItem; radius: 40; cached: true } }
    }
    Rectangle { anchors.fill: parent; color: '#55212833' }
    MouseArea {
        anchors.fill: parent; onClicked: grid.shown = false
        onWheel: { grid.navigate(wheel.angleDelta.y < 0 ? Qt.Key_Down : Qt.Key_Up); wheel.accepted = true; }
    }
    Rectangle {
        id: panel
        x: 320; y: 212; width: 1280; height: 710; radius: 40; color: '#93444c59'
        border.width: 1; border.color: '#45ffffff'
        transform: Scale {
            origin.x: grid.origin.x - panel.x; origin.y: grid.origin.y - panel.y
            xScale: 0.55 + 0.45 * grid.opacity; yScale: xScale
        }
        MouseArea { anchors.fill: parent }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; y: -96; width: Math.min(1120, heading.implicitWidth + 52); height: 72; radius: 17
            color: grid.selected < 0 ? '#eceff3' : 'transparent'
            Text {
                id: heading; anchors.centerIn: parent; width: Math.min(1060, implicitWidth)
                text: grid.folder ? grid.folder.name : ''; elide: Text.ElideRight
                color: grid.selected < 0 ? '#20252a' : 'white'
                font.family: Style.font; font.weight: Font.DemiBold; font.pixelSize: 44
            }
            MouseArea { anchors.fill: parent; onClicked: grid.renameRequested() }
        }
        Item {
            x: 52; y: 32; width: 1176; height: 658; clip: true
            Item {
                width: parent.width
                y: 22 - Math.max(0, Math.floor(grid.selected / grid.columns) - 2) * 214
                Behavior on y { NumberAnimation { duration: 160 } }
                Repeater {
                    model: grid.members
                    delegate: Tile {
                        app: modelData; x: 22 + (index % grid.columns) * 286; y: Math.floor(index / grid.columns) * 214
                        focused: grid.selected === index; inGrid: true
                        MouseArea {
                            anchors.fill: parent; hoverEnabled: true
                            onPositionChanged: grid.selected = index
                            onClicked: { grid.selected = index; grid.activate(); }
                            onPressAndHold: { grid.selected = index; grid.manage(); }
                        }
                    }
                }
            }
        }
    }
}
