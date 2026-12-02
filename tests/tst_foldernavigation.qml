import QtQuick 2.9
import QtTest 1.2
import "../app" as Launcher

Item {
    width: 640; height: 360
    Rectangle { id: scene; anchors.fill: parent; color: '#314056' }
    Item { id: sourceTile; x: 20; y: 40; width: 250; height: 150 }
    Launcher.FolderGrid {
        id: grid; anchors.fill: parent; backgroundItem: scene
        onReorderRequested: {
            var items = members.slice();
            var ids = items.map(function (app) { return app.id; });
            items.splice(ids.indexOf(targetId), 0, items.splice(ids.indexOf(memberId), 1)[0]);
            folder = {id: folder.id, name: folder.name, members: items};
        }
    }
    TestCase {
        name: "FolderNavigation"
        when: windowShown

        function group(size) {
            var members = [];
            for (var i = 0; i < size; i++) members.push({id: 'app' + i, name: 'App ' + i});
            return {id: 'folder:review', name: 'Review', members: members};
        }
        function enter(size) {
            grid.folder = group(size);
            grid.open(grid.folder, null);
            verify(!grid.canNavigate);
            tryCompare(grid, 'canNavigate', true);
        }
        function cleanup() {
            grid.shown = false;
            tryCompare(grid, 'blocking', false);
        }
        function test_incompleteRow() {
            enter(5);
            grid.navigate(Qt.Key_Right);
            grid.navigate(Qt.Key_Right);
            grid.navigate(Qt.Key_Down);
            compare(grid.selected, 4);
            grid.navigate(Qt.Key_Right);
            compare(grid.selected, 4);
        }
        function test_pageAndTitleFocus() {
            enter(10);
            for (var i = 0; i < 2; i++) grid.navigate(Qt.Key_Down);
            for (i = 0; i < 3; i++) grid.navigate(Qt.Key_Right);
            compare(grid.page, 1);
            compare(grid.selected, 9);
            grid.navigate(Qt.Key_Left);
            compare(grid.page, 1);
            tryCompare(grid, 'canNavigate', true);
            grid.navigate(Qt.Key_Right);
            compare(grid.selected, 9);
            grid.navigate(Qt.Key_Left);
            tryCompare(grid, 'canNavigate', true);
            compare(grid.selected, 2);
            grid.navigate(Qt.Key_Up);
            compare(grid.selected, -1);
            grid.navigate(Qt.Key_Down);
            compare(grid.selected, 2);
        }
        function test_shrinkingInventory() {
            enter(10);
            grid.flip(1);
            grid.folder = group(1);
            compare(grid.page, 0);
            compare(grid.pagePosition, 0);
            compare(grid.selected, 0);
            grid.folder = group(0);
            tryCompare(grid, 'blocking', false);
        }
        function test_reorderAcrossPages() {
            enter(10);
            grid.selected = 8;
            var tile = grid.tileAt(8);
            grid.startEditing();
            grid.navigate(Qt.Key_Right);
            tryCompare(grid, 'canNavigate', true);
            compare(grid.page, 1);
            compare(grid.editingId, 'app8');
            compare(grid.members[9].id, 'app8');
            compare(grid.tileAt(9), tile);
            grid.activate();
            verify(!grid.editing);
            verify(grid.shown);
        }
        function test_closeWaitsForMemberDefocus() {
            enter(3);
            var tile = grid.tileAt(0);
            tryVerify(function () { return tile.scale > 1.21; });
            grid.shown = false;
            verify(grid.waitingForRelease);
            compare(grid.expansion, 1);
            tryVerify(function () { return !grid.waitingForRelease; });
            verify(Math.abs(tile.scale - 1) < 0.0001);
            tryCompare(grid, 'blocking', false);
        }
        function test_returnToSettledHomeTile() {
            grid.folder = group(1);
            sourceTile.scale = 1.08;
            grid.open(grid.folder, sourceTile);
            compare(grid.originScale, sourceTile.scale);
            sourceTile.scale = 1.224;
            tryCompare(grid, 'canNavigate', true);
            grid.shown = false;
            tryCompare(grid, 'blocking', false);
            compare(grid.originScale, sourceTile.scale);
        }
    }
}
