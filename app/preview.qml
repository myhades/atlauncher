import QtQuick 2.9
import QtQuick.Window 2.3
import "."
import "Catalog.js" as Cat
import "Store.js" as Store

/* Desktop preview (qmlscene preview.qml): Home in a window scaled to fit, with local system-service stubs.
   Scripted runs for checking layouts: --steps="keys:Right,Right wait:800 shot:/path.png ..." —
   steps run in order, then the preview quits. */
Window {
    id: win
    readonly property bool scripted: Qt.application.arguments.some(function(a) { return a.indexOf('--steps=') === 0; })
    readonly property real targetWidth: 2560 / Screen.devicePixelRatio
    readonly property real windowedWidth: Math.min(targetWidth, Screen.desktopAvailableWidth - 32, (Screen.desktopAvailableHeight - 72) * 16 / 9)
    width: snapshot ? windowedWidth : 960
    height: snapshot ? windowedWidth * 9 / 16 : 540
    visibility: snapshot && !scripted && Qt.application.arguments.indexOf('--windowed') < 0 ? Window.FullScreen : Window.Windowed
    color: 'black'
    title: 'ATLauncher - Local Preview'
    readonly property var snapshot: typeof tvSnapshot === 'undefined' ? null : tvSnapshot
    readonly property var home: player.item
    Shortcut { sequence: "F5"; enabled: !!win.snapshot; onActivated: previewHost.reload(home && home.apps[home.selected] ? home.apps[home.selected].id : '') }
    Shortcut { sequence: "F11"; onActivated: win.visibility === Window.FullScreen ? win.showNormal() : win.showFullScreen() }

    QtObject {
        id: lunaStub
        function call(uri, payload, done) {
            if (!done) return;
            if (win.snapshot && uri === 'luna://com.webos.service.eim/getAllInputStatus') {
                var inventory = win.snapshot.state.inputInventory || [];
                done({returnValue: true, devices: inventory.map(function(d) {
                    return { appId: d.id, label: d.label, id: d.port, connected: d.connected };
                })});
            } else if (win.snapshot && (uri === 'luna://com.webos.appInstallService/remove' ||
                                        uri === 'luna://com.webos.appInstallService/dev/remove')) {
                // Simulate an inventory notification for this preview session only.
                var map = {}, installedApps = win.home.pendingInventory || win.home.installed;
                Object.keys(installedApps).forEach(function (id) { if (id !== payload.id) map[id] = installedApps[id]; });
                done({returnValue: true});
                win.home.receiveInventory(map);
            } else {
                // The preview reads locale and clock from its snapshot; system actions stay local.
                done({returnValue: false});
            }
        }
    }

    Loader {
        id: player
        active: false
        width: 1920; height: 1080
        anchors.centerIn: parent
        anchors.alignWhenCentered: false
        clip: true
        scale: Math.min(win.width / width, win.height / height)
        focus: true
        sourceComponent: Component {
            Home {
                luna: lunaStub
                appId: 'com.ratelimits.atlauncher'
                version: 'preview'
                launchParams: ({ focus: win.snapshot && win.snapshot.focus || '',
                                 activateType: Qt.application.arguments.indexOf('--settings') >= 0 ? 'settings' : '' })
                tvLanguage: win.snapshot ? win.snapshot.language : Qt.locale().name.replace('_', '-')
                tvRegion: win.snapshot && win.snapshot.region || 'US'
                tvTimeFormat: win.snapshot && win.snapshot.timeFormat || 'HH12'
                watchInventory: false
                loadPreviewIcons: win.snapshot ? function () { return previewHost.readIcons(); } : null
                installed: win.snapshot ? win.snapshot.installed : null
                layerCatalog: win.snapshot ? win.snapshot.layers : ({})
                shelfOverrides: win.snapshot && win.snapshot.shelfOverrides || ({})
                badgeRoot: win.snapshot && win.snapshot.badgeRoot || ''
                soundDirectory: Qt.resolvedUrl('../.preview/custom/sounds')
                pointerEnabled: !win.scripted
                focus: true
            }
        }
        onLoaded: item.forceActiveFocus()
    }

    // ---- Scripted steps ----
    property var steps: []
    function keyCode(name) {
        return { Left: Qt.Key_Left, Right: Qt.Key_Right, Up: Qt.Key_Up, Down: Qt.Key_Down, Ok: Qt.Key_Return, Back: Qt.Key_Escape }[name];
    }
    Timer {
        id: runner
        interval: 10
        onTriggered: {
            if (!win.steps.length) { Qt.quit(); return; }
            var step = win.steps.shift(), kind = step.split(':')[0], arg = step.slice(kind.length + 1);
            interval = 10;
            if (kind === 'wait') interval = parseInt(arg, 10);
            else if (kind === 'keys') {
                arg.split(',').forEach(function (k) { driver.queue.push(k); });
                driver.start();
                interval = arg.split(',').length * 180 + 50;
            } else if (kind === 'js') { eval(arg); }
            else if (kind === 'menu') {
                // menu:3 = Quit / Edit / Delete (a running app), menu:2 = Edit / Delete, beside the selected app.
                var rows = [{ id: 'edit', label: Ui.text('Edit Home Screen'), glyph: 'edit' }, { id: 'delete', label: Ui.text('Delete App'), glyph: 'delete', red: true }];
                if (arg === '3') rows.unshift({ id: 'quit', label: Ui.text('Quit App'), glyph: 'quit' });
                home.menuApp = home.apps[home.selected];
                home.showMenu(rows);
                interval = 500;
            }
            else if (kind === 'shot') {
                var path = arg;
                // Continue only once the frame is saved (an occluded window renders no frames on macOS).
                home.grabToImage(function (r) { r.saveToFile(path); console.log('saved', path); runner.start(); });
                return;
            }
            start();
        }
    }
    Timer {
        id: driver
        interval: 180
        repeat: true
        property var queue: []
        onTriggered: {
            if (!queue.length) { stop(); return; }
            var k = queue.shift();
            if (k === 'Hold') { home.openAppMenu(); return; }
            var code = win.keyCode(k);
            // Straight into Home's key handlers (qmlscene has no key injection from scripts).
            home.keyDown(code, false);
            home.keyUp(code, false);
        }
    }
    Component.onCompleted: {
        if (snapshot) {
            Cat.DATA_DIR = snapshot.dataPath;
            if (Store.get('previewSeed', '') !== snapshot.id) {
                Object.keys(snapshot.state).forEach(function(key) { Store.set(key, snapshot.state[key]); });
                Store.set('previewSeed', snapshot.id);
            } else if (snapshot.state.tmdb && Store.get('previewMediaRoot', '') !== snapshot.mediaRoot) {
                Store.set('tmdb', snapshot.state.tmdb);
            }
            if (Store.get('previewMediaRoot', '') !== snapshot.mediaRoot)
                Store.set('previewMediaRoot', snapshot.mediaRoot);
        }
        player.active = true;
        var env = Qt.application.arguments.filter(function (a) { return a.indexOf('--steps=') === 0; })[0];
        if (env) { steps = env.slice(8).split(' ').filter(function (s) { return s; }); runner.start(); }
    }
}
