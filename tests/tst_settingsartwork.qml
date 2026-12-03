import QtQuick 2.9
import QtTest 1.2
import "../app" as Launcher

Item {
    width: 640; height: 240
    Launcher.SettingsAppArtwork { id: art; width: 400; height: 240; opacity: presence }
    Image {
        id: square
        x: art.width; width: art.height; height: art.height
        source: "../app/icon.png"
    }
    TestCase {
        name: "SettingsAppArtwork"
        when: windowShown
        readonly property string displayed: art.shown.app ? art.shown.app.id : ''

        function focusApp(id) {
            art.requested = {id: id, name: id, tile: Qt.resolvedUrl("../app/icons/atlauncher.settings.png")};
        }
        function test_nativeSquareAtMediumSize() {
            art.requested = {id: 'native', icon: square.source.toString()};
            tryCompare(this, 'displayed', 'native');
            tryCompare(art, 'presence', 1);
            tryCompare(square, 'status', Image.Ready);
            var preview = grabImage(art);
            var reference = grabImage(square);
            var inset = (art.width - square.width) / 2;
            // Compare off-centre interior pixels with the original fitted to one tile height.
            [48, 96, 168].forEach(function (x) {
                var y = 120;
                verify(Qt.colorEqual(preview.pixel(inset + x, y), reference.pixel(x, y)),
                       'Native artwork differs at x=' + x);
            });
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
