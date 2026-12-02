import QtQuick 2.9
import "."
import "FolderMotion.js" as Motion
import "FolderLayout.js" as Layout

Item {
    id: grid
    property Item backgroundItem
    property real iconScale: 1.67
    property bool shown: false
    property string menuMember: ''
    property bool inputBlocked: false
    property bool suspendFocus: false
    property bool holding: false
    property int holdInterval: 550
    property string editingId: ''
    readonly property bool editing: editingId !== ''
    property bool waitingForRelease: false
    property bool membersFocused: false
    readonly property bool blocking: shown || waitingForRelease || motion.running || expansion > 0
    property string folderId: ''
    property var folder
    readonly property var members: folder ? folder.members : []
    readonly property var memberById: {
        var lookup = {};
        members.forEach(function (app) { lookup[app.id] = app; });
        return lookup;
    }
    readonly property int columns: 3
    readonly property int capacity: columns * 3
    readonly property int pageCount: Math.ceil(members.length / capacity)
    property int page: 0
    property int selected: 0
    property int headingReturn: 0
    readonly property real pagePosition: slide.value
    readonly property bool canNavigate: membersFocused && !slide.running
    // Closing from a later page resolves to the first nine items on the home tile.
    readonly property real thumbnailMix: !shown && page > 0 ? Math.max(0, Math.min(1, (0.40 - expansion) / 0.34)) : 0
    property real originScale: 1
    property point origin
    property Item homeTile
    readonly property real expansion: motion.value
    readonly property real panelOpacity: Math.min(1, expansion * 32)
    // Reveal the home tile in the blurred backdrop after the moving panel clears it.
    readonly property real homeThumbnailOpacity: Math.max(1 - panelOpacity, Math.min(1, (expansion - 0.16) / 0.28))
    signal launchMember(var member)
    signal renameRequested()
    signal menuRequested()
    signal pointerHeld()
    signal pointerReleased()
    signal reorderRequested(string memberId, string targetId)

    function tileAt(index) {
        var slot = slots.itemAt(index);
        return slot ? slot.item : null;
    }
    function startEditing() {
        if (!shown || !members[selected]) return;
        editingId = members[selected].id; editIdle.restart();
    }
    function finishEditing() { editingId = ''; editIdle.stop(); }
    Timer { id: editIdle; interval: 30000; onTriggered: grid.finishEditing() }
    function selectMember(index) {
        if (index < 0 || index >= members.length || index === selected) return;
        var target = members[index].id;
        selected = index;
        if (editing) { editIdle.restart(); reorderRequested(editingId, target); }
    }
    function syncSlots() {
        var ids = blocking ? members.map(function (m) { return m.id; }) : [];
        for (var i = 0; i < ids.length; ++i) {
            if (i < slotModel.count && slotModel.get(i).aid === ids[i]) continue;
            var j = i + 1;
            while (j < slotModel.count && slotModel.get(j).aid !== ids[i]) ++j;
            if (j < slotModel.count) slotModel.move(j, i, 1);
            else slotModel.insert(i, {aid: ids[i]});
        }
        if (slotModel.count > ids.length) slotModel.remove(ids.length, slotModel.count - ids.length);
    }
    ListModel { id: slotModel }
    onBlockingChanged: syncSlots()

    function readHomeTile() {
        if (!homeTile) return;
        origin = homeTile.mapToItem(grid, homeTile.width / 2, homeTile.height / 2);
        originScale = homeTile.width * homeTile.scale / Layout.tileWidth;
    }
    function open(item, tile) {
        homeTile = tile || null;
        originScale = 1; origin = Qt.point(width / 2, height / 2);
        readHomeTile();
        slide.stop();
        page = 0; slide.value = 0; selected = 0; headingReturn = 0;
        folderId = item.id; shown = true;
    }
    function activate() {
        if (!canNavigate || inputBlocked) return;
        if (editing) { finishEditing(); return; }
        if (selected < 0) renameRequested();
        else if (members[selected]) launchMember(members[selected]);
    }
    function flip(target) {
        if (!canNavigate || target < 0 || target >= pageCount || target === page) return;
        var row = Math.floor(Math.max(0, selected % capacity) / columns);
        var first = target * capacity;
        var last = Math.min(capacity, members.length - first) - 1;
        var column = target > page ? 0 : columns - 1;
        row = Math.min(row, Math.floor(last / columns));
        selectMember(first + Math.min(last, row * columns + column));
        page = target;
        slide.travel(slide.value, target, Motion.paging, 0, 0);
    }
    function navigate(key) {
        if (!canNavigate || inputBlocked) return;
        var start = page * capacity;
        var count = Math.min(capacity, members.length - start);
        var local = selected - start;
        if (selected < 0) {
            if (key === Qt.Key_Down) selected = Math.min(start + count - 1, Math.max(start, headingReturn));
        } else if (key === Qt.Key_Up) {
            if (local < columns) { if (!editing) { headingReturn = selected; selected = -1; } }
            else selectMember(selected - columns);
        } else if (key === Qt.Key_Down) {
            if (Math.floor(local / columns) < Math.floor((count - 1) / columns))
                selectMember(start + Math.min(local + columns, count - 1));
        } else if (key === Qt.Key_Left) {
            if (local % columns) selectMember(selected - 1);
            else flip(page - 1);
        } else if (key === Qt.Key_Right) {
            if (local % columns < columns - 1 && local + 1 < count) selectMember(selected + 1);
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
        syncSlots();
        if (editing && !members.some(function (a) { return a.id === editingId; })) finishEditing();
        if (!shown) return;
        if (!members.length) { shown = false; return; }
        if (selected >= members.length) selected = members.length - 1;
        var lastPage = Math.floor((members.length - 1) / capacity);
        if (page > lastPage) {
            slide.stop();
            page = lastPage; slide.value = page;
        }
    }
    function finishRelease() {
        if (shown || !waitingForRelease) return;
        var tile = tileAt(selected);
        if (tile && Math.abs(tile.scale - 1) > 0.00001) return;
        if (selected < 0 && titleLight.running) return;
        // The home tile may still have been gaining focus when the folder was opened.
        if (expansion === 1) readHomeTile();
        motion.travel(expansion, 0, Motion.closing, 0, 0);
        waitingForRelease = false;
    }
    onShownChanged: {
        if (shown) {
            waitingForRelease = false;
            motion.travel(expansion, 1, Motion.opening, 0, 175);
        } else {
            finishEditing();
            motion.stop(); waitingForRelease = true; membersFocused = false;
            Qt.callLater(finishRelease);
        }
    }
    FolderTransition { id: motion; onFinished: grid.membersFocused = grid.shown }
    FolderTransition { id: slide }
    TimedBlend { id: menuShade; active: grid.menuMember !== ""; inMs: 150; outMs: 180 }
    visible: blocking
    Loader {
        anchors.fill: parent; active: grid.blocking
        opacity: Math.min(1, grid.expansion * 5)
        sourceComponent: FolderBackdrop { scene: grid.backgroundItem }
    }
    Rectangle { anchors.fill: parent; color: 'black'; opacity: 0.24 * menuShade.progress }
    MouseArea {
        anchors.fill: parent; onClicked: { if (grid.editing) grid.finishEditing(); else grid.shown = false; }
        onWheel: grid.scroll(wheel)
    }
    Rectangle {
        id: panel
        readonly property real openWidth: 1220
        readonly property real openHeight: 768
        width: Layout.between(Layout.tileWidth * grid.originScale, openWidth, grid.expansion)
        height: Layout.between(Layout.tileHeight * grid.originScale, openHeight, grid.expansion)
        radius: Layout.between(28 * grid.originScale, 42, grid.expansion)
        color: Qt.rgba(0.32 - 0.11 * grid.expansion, 0.34 - 0.09 * grid.expansion,
                       0.37 - 0.06 * grid.expansion, 0.86 - 0.57 * grid.expansion)
        border.width: 2; border.color: '#2de1e8f2'
        opacity: grid.panelOpacity
        x: Layout.between(grid.origin.x, grid.width / 2, grid.expansion) - width / 2
        y: Layout.between(grid.origin.y, grid.height / 2, grid.expansion) - height / 2
        MouseArea { anchors.fill: parent }
        Rectangle {
            id: titlePill
            readonly property bool highlighted: grid.membersFocused && grid.selected < 0 && !grid.suspendFocus
            onHighlightedChanged: titleLight.travel(titleLight.value, highlighted ? 1 : 0, highlighted ? Motion.titleGain : Motion.titleLoss, 0, 0)
            FolderTransition { id: titleLight; onFinished: grid.finishRelease() }
            anchors.horizontalCenter: parent.horizontalCenter
            y: -height - 26; height: 101; width: Math.min(1110, heading.implicitWidth + 100)
            scale: 1 + 0.021 * titleLight.value
            radius: height / 2; antialiasing: true
            color: Qt.rgba(0.16 + 0.74 * titleLight.value, 0.19 + 0.74 * titleLight.value, 0.23 + 0.73 * titleLight.value, 0.75 + 0.22 * titleLight.value)
            opacity: grid.expansion
            Text {
                id: heading; anchors.centerIn: parent; width: Math.min(980, implicitWidth)
                text: grid.folder ? grid.folder.name : ''; elide: Text.ElideRight
                color: Qt.rgba(0.95 - 0.84 * titleLight.value, 0.96 - 0.81 * titleLight.value, 0.98 - 0.78 * titleLight.value, 1)
                font.family: Style.face(text); font.weight: Font.Bold; font.pixelSize: 49
            }
            MouseArea {
                anchors.fill: parent; enabled: grid.canNavigate && !grid.editing && !grid.inputBlocked
                onClicked: {
                    if (grid.selected >= 0) grid.headingReturn = grid.selected;
                    grid.selected = -1; grid.renameRequested();
                }
            }
        }
        MouseArea {
            id: viewport
            anchors.fill: parent; clip: true
            drag.target: grid.canNavigate && !grid.editing && !grid.inputBlocked && grid.pageCount > 1 ? swipe : null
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
                    id: slots
                    model: slotModel
                    delegate: Loader {
                        id: slot
                        readonly property int sheet: Math.floor(index / grid.capacity)
                        readonly property int cell: index % grid.capacity
                        readonly property int memberIndex: index
                        readonly property var member: grid.memberById[aid] || ({id: aid})
                        active: Math.abs(sheet - grid.pagePosition) <= 1 || (sheet === 0 && grid.thumbnailMix > 0)
                        opacity: grid.thumbnailMix > 0 ? (sheet === 0 ? grid.thumbnailMix : 1 - grid.thumbnailMix) : 1
                        width: Layout.tileWidth; height: Layout.tileHeight
                        readonly property int column: cell % grid.columns
                        readonly property int row: Math.floor(cell / grid.columns)
                        scale: Layout.between(Layout.miniWidth / width * grid.originScale, 1, grid.expansion)
                        x: (sheet === 0 && grid.thumbnailMix > 0 ? grid.pagePosition : sheet) * viewport.width - width / 2 + Layout.between(
                               (Layout.insetX + column * Layout.columnPitch + Layout.miniWidth / 2) * grid.originScale,
                               panel.openWidth / 2 + (column - 1) * 400, grid.expansion)
                        y: -height / 2 + Layout.between(
                               (Layout.insetY + row * Layout.rowPitch + Layout.miniHeight / 2) * grid.originScale,
                               122 + row * 241, grid.expansion)
                        Behavior on x { enabled: grid.editing; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on y { enabled: grid.editing; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        z: grid.selected === index ? 1 : 0
                        sourceComponent: Tile {
                            app: slot.member; inGrid: true; labelWidth: 344
                            iconScale: grid.iconScale
                            focused: grid.canNavigate && !grid.suspendFocus && !viewport.drag.active && grid.selected === slot.memberIndex
                            editing: grid.editingId !== '' && grid.editingId === app.id
                            menuSelected: grid.menuMember === app.id
                            holding: focused && grid.holding && !grid.editing
                            onScaleChanged: if (grid.waitingForRelease) grid.finishRelease()
                            MouseArea {
                                anchors.fill: parent; enabled: grid.canNavigate && slot.sheet === grid.page
                                pressAndHoldInterval: grid.holdInterval
                                onPressed: grid.pointerHeld()
                                onReleased: grid.pointerReleased()
                                onCanceled: grid.pointerReleased()
                                hoverEnabled: enabled
                                property point last: Qt.point(-1, -1)
                                onEntered: last = mapToItem(null, mouseX, mouseY)
                                onPositionChanged: {
                                    var point = mapToItem(null, mouse.x, mouse.y);
                                    if (!grid.inputBlocked && !grid.editing && last.x >= 0 && (last.x !== point.x || last.y !== point.y)) grid.selected = slot.memberIndex;
                                    last = point;
                                }
                                onExited: last = Qt.point(-1, -1)
                                onClicked: if (!grid.inputBlocked) { grid.selectMember(slot.memberIndex); grid.activate(); }
                                onPressAndHold: if (!grid.editing && !grid.inputBlocked) { grid.selected = slot.memberIndex; grid.menuRequested(); }
                            }
                        }
                    }
                }
                Rectangle {
                    z: 0.5; x: grid.pagePosition * viewport.width
                    width: viewport.width; height: viewport.height; radius: panel.radius
                    color: 'black'; opacity: 0.26 * menuShade.progress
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
