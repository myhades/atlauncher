import QtQuick 2.9
import QtTest 1.2
import "../app" as Launcher

Item {
    width: 400; height: 240
    Launcher.SettingsAppArtwork { id: art; anchors.fill: parent; opacity: presence }
    TestCase {
        name: "SettingsAppArtwork"
        when: windowShown
        readonly property string displayed: art.shown.app ? art.shown.app.id : ''

        function focusApp(id) {
            art.requested = {id: id, name: id, tile: Qt.resolvedUrl("../app/icons/atlauncher.settings.png")};
        }
        function test_fastScrollAndRetarget() {
            focusApp('A');
            tryCompare(this, 'displayed', 'A');
            tryCompare(art, 'presence', 1);
            focusApp('B');
            focusApp('C');
            compare(art.incoming.app, null);
            tryVerify(function () { return art.mix > 0 && art.incoming.app.id === 'C'; });
            focusApp('D');
            tryCompare(this, 'displayed', 'D');
            verify(art.shown.ready);
            art.requested = null;
            tryCompare(art, 'presence', 0);
        }
    }
}
