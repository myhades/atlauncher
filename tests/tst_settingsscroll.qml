import QtQuick 2.9
import QtTest 1.2
import "../app" as Launcher

Item {
    width: 960; height: 540
    Launcher.SettingsView {
        id: view
        transformOrigin: Item.TopLeft; scale: 0.5
        opened: true; reveal: 1
    }
    TestCase {
        name: "SettingsScroll"
        when: windowShown
        SignalSpy { id: deferred; target: view; signalName: "deferredKeyReady" }

        function model(count, twoLines) {
            var rows = [];
            for (var i = 0; i < count; ++i) rows.push({label: String(i)});
            return {title: "List", rows: rows, twoLineRows: !!twoLines};
        }
        function init() { view.reset(); }
        function test_inputWaitsForSlideCompletion() {
            deferred.clear();
            view.present('parent', model(2), 0, 0);
            view.present('child', model(2), 0, 1);
            view.pendingKey = Qt.Key_Back;
            tryVerify(function () { return view.titleMix > 0 && view.titleMix < 1; });
            view.present('child', model(2), 0, 0); // A live data refresh can occur during the slide.
            compare(deferred.count, 0);
            tryCompare(deferred, 'count', 1);
            compare(view.titleMix, 1);
            compare(view.otherPanel.pageId, '');
            compare(deferred.signalArguments[0][0], Qt.Key_Back);
            compare(view.pendingKey, 0);
        }
        function settle() {
            var panel = view.currentPanel;
            tryCompare(panel, 'scrollOffset', panel.scrollDestination);
        }
        function test_directionChanges_data() {
            return [{tag: 'single-line', twoLines: false}, {tag: 'two-line', twoLines: true}];
        }
        function test_directionChanges(data) {
            view.present('list', model(40, data.twoLines), 0, 0);
            var p = view.currentPanel;
            compare(p.scrollOffset, 0);
            view.selectRow(18); settle();
            var offset = p.scrollOffset;
            var secondBelowEnd = p.topInset + p.rowOffsets[20] - offset + p.rowHeight;
            fuzzyCompare(secondBelowEnd, 870 + p.rowHeight * 0.1, 0.01);

            view.selectRow(17);
            compare(p.scrollDestination, offset);
            view.present('list', model(40, data.twoLines), 17, 0);
            compare(p.scrollOffset, offset);
            view.selectRow(18);
            compare(p.scrollDestination, offset);
            view.selectRow(10); settle();
            verify(p.scrollOffset < offset);
            var secondAbove = p.topInset + p.rowOffsets[8] - p.scrollOffset;
            fuzzyCompare(secondAbove, -p.rowHeight * 0.1, 0.01);
            view.selectRow(11);
            compare(p.scrollDestination, p.scrollOffset);
            view.selectRow(39); settle();
            compare(p.scrollOffset, p.maxScroll);
            view.selectRow(0); settle();
            compare(p.scrollOffset, 0);
        }
        function test_reverseDuringScroll() {
            view.present('list', model(40), 13, 0);
            var p = view.currentPanel, start = p.scrollOffset;
            view.selectRow(14);
            tryVerify(function () { return p.scrollOffset > start && p.scrollOffset < p.scrollDestination; });
            view.selectRow(13);
            var stopped = p.scrollOffset;
            wait(275);
            compare(p.scrollOffset, stopped);
        }
        function test_shortAndShrinkingLists() {
            view.present('list', model(40), 20, 0);
            var p = view.currentPanel;
            verify(p.scrollOffset > 0);
            view.present('list', model(3), 2, 0);
            compare(p.scrollOffset, 0);
            view.selectRow(0);
            compare(p.scrollDestination, 0);
        }
    }
}
