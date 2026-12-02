import QtQuick 2.9
import QtTest 1.2
import "../app" as Launcher

Item {
    width: 640; height: 360
    Rectangle { id: scene; anchors.fill: parent; color: '#314056' }
    Launcher.FolderGrid { id: grid; anchors.fill: parent; backgroundItem: scene }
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
            grid.open(grid.folder, Qt.point(80, 90));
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
    }
}
