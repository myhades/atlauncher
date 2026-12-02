import QtQuick 2.9
import "."
import "FolderMotion.js" as Motion

Item {
    id: grid
    property Item backgroundItem
    property real iconScale: 1.67
    property bool shown: false
    property bool membersFocused: false
    readonly property bool blocking: shown || motion.running || expansion > 0
    property string folderId: ''
    property var folder
    readonly property var members: folder ? folder.members : []
    readonly property int columns: 3
    readonly property int capacity: columns * 3
    readonly property int pageCount: Math.ceil(members.length / capacity)
    property int page: 0
    property int selected: 0
    property int headingReturn: 0
    readonly property real pagePosition: slide.value
    readonly property bool canNavigate: membersFocused && !slide.running
    property real originScale: 0.22
    property point origin
    readonly property real expansion: motion.value
    readonly property real panelOpacity: Math.min(1, expansion * 32)
    // Once defocused, the original folder belongs in the blurred home backdrop again.
    readonly property real homeThumbnailOpacity: Math.max(1 - panelOpacity, Math.min(1, (expansion - 0.16) / 0.28))
    signal launchMember(var member)
    signal renameRequested()
    signal manageRequested()

    function open(item, point, tileWidth) {
        originScale = (tileWidth || 250) / panel.width;
        origin = point || Qt.point(width / 2, height / 2);
        slide.stop();
        page = 0; slide.value = 0; selected = 0; headingReturn = 0;
        folderId = item.id; shown = true;
    }
    function activate() {
        if (!canNavigate) return;
        if (selected < 0) renameRequested();
        else if (members[selected]) launchMember(members[selected]);
    }
    function manage() { if (canNavigate && folder && selected >= 0) manageRequested(); }
    function flip(target) {
        if (!canNavigate || target < 0 || target >= pageCount || target === page) return;
        var row = Math.floor(Math.max(0, selected % capacity) / columns);
        var first = target * capacity;
        var last = Math.min(capacity, members.length - first) - 1;
        var column = target > page ? 0 : columns - 1;
        row = Math.min(row, Math.floor(last / columns));
        selected = first + Math.min(last, row * columns + column);
        page = target;
        slide.travel(slide.value, target, Motion.paging, 0, 0);
    }
    function navigate(key) {
        if (!canNavigate) return;
        var start = page * capacity;
        var count = Math.min(capacity, members.length - start);
        var local = selected - start;
        if (selected < 0) {
            if (key === Qt.Key_Down) selected = Math.min(start + count - 1, Math.max(start, headingReturn));
        } else if (key === Qt.Key_Up) {
            if (local < columns) { headingReturn = selected; selected = -1; }
            else selected -= columns;
        } else if (key === Qt.Key_Down) {
            if (Math.floor(local / columns) < Math.floor((count - 1) / columns))
                selected = start + Math.min(local + columns, count - 1);
        } else if (key === Qt.Key_Left) {
            if (local % columns) selected--;
            else flip(page - 1);
        } else if (key === Qt.Key_Right) {
            if (local % columns < columns - 1 && local + 1 < count) selected++;
            else flip(page + 1);
        }
    }
    function scroll(wheel) {
        if (Math.abs(wheel.angleDelta.x) > Math.abs(wheel.angleDelta.y))
            flip(page + (wheel.angleDelta.x < 0 ? 1 : -1));
        else navigate(wheel.angleDelta.y < 0 ? Qt.Key_Down : Qt.Key_Up);
        wheel.accepted = true;
    }
    onMembersChanged: {
        if (!shown) return;
        if (!members.length) { shown = false; return; }
        if (selected >= members.length) selected = members.length - 1;
        var lastPage = Math.floor((members.length - 1) / capacity);
        if (page > lastPage) {
            slide.stop();
            page = lastPage; slide.value = page;
        }
    }
    onShownChanged: {
        var release = !shown && membersFocused ? 170 : 0;
        if (!shown && expansion === 1) originScale = 250 / panel.width;
        membersFocused = false;
        motion.travel(expansion, shown ? 1 : 0, shown ? Motion.opening : Motion.closing, release, shown ? 225 : 0);
    }
    FolderTransition { id: motion; onFinished: grid.membersFocused = grid.shown }
    FolderTransition { id: slide }
    visible: blocking
    Loader {
        anchors.fill: parent; active: grid.blocking
        opacity: Math.min(1, grid.expansion * 5)
        sourceComponent: FolderBackdrop { scene: grid.backgroundItem }
    }
    MouseArea {
        anchors.fill: parent; onClicked: grid.shown = false
        onWheel: grid.scroll(wheel)
    }
    Rectangle {
        id: panel
        width: 1220; height: 768; radius: 42
        color: '#49364050'; border.width: 2; border.color: '#2de1e8f2'
        scale: grid.originScale + (1 - grid.originScale) * grid.expansion
        // The home thumbnail hands over its pixels near the origin, before the grid travels.
        opacity: grid.panelOpacity
        x: grid.origin.x + (grid.width / 2 - grid.origin.x) * grid.expansion - width / 2
        y: grid.origin.y + (grid.height / 2 - grid.origin.y) * grid.expansion - height / 2
        MouseArea { anchors.fill: parent }
        Rectangle {
            id: titlePill
            readonly property bool highlighted: grid.membersFocused && grid.selected < 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: -104; height: 72; width: Math.min(1056, heading.implicitWidth + 76)
            radius: height / 2; antialiasing: true
            color: highlighted ? '#e7edf4' : '#b42a303b'
            opacity: grid.expansion
            Text {
                id: heading; anchors.centerIn: parent; width: Math.min(980, implicitWidth)
                text: grid.folder ? grid.folder.name : ''; elide: Text.ElideRight
                color: titlePill.highlighted ? '#1b2633' : '#f2f4f8'
                font.family: Style.face(text); font.weight: Font.DemiBold; font.pixelSize: 39
            }
            MouseArea {
                anchors.fill: parent; enabled: grid.canNavigate
                onClicked: {
                    if (grid.selected >= 0) grid.headingReturn = grid.selected;
                    grid.selected = -1; grid.renameRequested();
                }
            }
        }
        MouseArea {
            id: viewport
            anchors.fill: parent; clip: true
            drag.target: grid.canNavigate && grid.pageCount > 1 ? swipe : null
            drag.filterChildren: true; drag.axis: Drag.XAxis
            drag.minimumX: grid.page < grid.pageCount - 1 ? -width : 0
            drag.maximumX: grid.page > 0 ? width : 0
            onWheel: grid.scroll(wheel)
            function endSwipe(cancelled) {
                if (!swipe.x) return;
                var fraction = swipe.x / width;
                slide.value = grid.page - fraction;
                swipe.x = 0;
                if (!cancelled && Math.abs(fraction) >= 0.10) grid.flip(grid.page + (fraction < 0 ? 1 : -1));
                else slide.travel(slide.value, grid.page, Motion.paging, 0, 0);
            }
            onReleased: endSwipe(false)
            onCanceled: endSwipe(true)
            Item { id: swipe }
            Item {
                x: -grid.pagePosition * viewport.width + swipe.x
                width: viewport.width * grid.pageCount; height: viewport.height
                Repeater {
                    model: grid.blocking ? grid.members : []
                    delegate: Loader {
                        id: slot
                        readonly property int sheet: Math.floor(index / grid.capacity)
                        readonly property int cell: index % grid.capacity
                        readonly property int memberIndex: index
                        readonly property var member: modelData
                        active: Math.abs(sheet - grid.pagePosition) <= 1
                        width: 250; height: 150
                        // The thumbnail has a slightly larger image-to-container ratio than the open grid.
                        scale: 1 + (56 / width * panel.width / 250 - 1) * (1 - grid.expansion)
                        x: sheet * viewport.width + viewport.width / 2 - width / 2 + (cell % grid.columns - 1) * 394
                        y: 50 + Math.floor(cell / grid.columns) * 239
                        z: grid.selected === index ? 1 : 0
                        sourceComponent: Tile {
                            app: slot.member; inGrid: true; labelWidth: 344
                            iconScale: grid.iconScale
                            focused: grid.canNavigate && !viewport.drag.active && grid.selected === slot.memberIndex
                            MouseArea {
                                anchors.fill: parent; enabled: grid.canNavigate && slot.sheet === grid.page
                                hoverEnabled: enabled
                                property point last: Qt.point(-1, -1)
                                onEntered: last = mapToItem(null, mouseX, mouseY)
                                onPositionChanged: {
                                    var point = mapToItem(null, mouse.x, mouse.y);
                                    if (last.x >= 0 && (last.x !== point.x || last.y !== point.y)) grid.selected = slot.memberIndex;
                                    last = point;
                                }
                                onExited: last = Qt.point(-1, -1)
                                onClicked: { grid.selected = slot.memberIndex; grid.activate(); }
                                onPressAndHold: { grid.selected = slot.memberIndex; grid.manage(); }
                            }
                        }
                    }
                }
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 9
            visible: grid.pageCount > 1; opacity: grid.expansion
            Repeater {
                model: grid.pageCount
                Item {
                    width: 28; height: 28
                    Rectangle {
                        anchors.centerIn: parent; width: 9; height: 9; radius: width / 2
                        color: '#edf2fa'; opacity: 0.32 + 0.68 * Math.max(0, 1 - Math.abs(index - grid.pagePosition))
                    }
                    MouseArea { anchors.fill: parent; onClicked: grid.flip(index) }
                }
            }
        }
    }
}
