import QtQuick 2.9
import QtGraphicalEffects 1.0
import "."
import "ShelfMotion.js" as Motion

// The settings surface covers the launcher immediately. Its controls can fade independently.
Item {
    id: view
    width: 1920
    height: 1080

    property bool opened: false
    property bool suspendFocus: false
    property real reveal: 0
    property string appearance: 'Automatic'
    property int localHour: new Date().getHours()
    readonly property bool light: appearance === 'Light' || (appearance === 'Automatic' && localHour >= 7 && localHour < 19)
    readonly property real lightMix: appearanceFade.running ? appearanceFade.mix : (light ? 1 : 0)
    readonly property color baseColor: Qt.tint('#1c1c1c', Qt.rgba(178/255, 177/255, 179/255, lightMix))
    onLightChanged: if (opened && reveal > 0 && appearanceFade) appearanceFade.begin(light)
    readonly property color illustrationColor: Qt.tint(baseColor, light ? '#4d000000' : '#40ffffff')
    readonly property color titleColor: Qt.tint(baseColor, light ? '#66000000' : '#40ffffff')
    readonly property color groupColor: Qt.tint(baseColor, light ? '#66000000' : '#4dffffff')
    readonly property color noteColor: Qt.tint(baseColor, light ? '#99000000' : '#82ffffff')
    readonly property color rowColor: Qt.tint(baseColor, light ? '#33ffffff' : '#19ffffff')
    readonly property color labelColor: light ? 'black' : 'white'
    readonly property color secondaryColor: Qt.tint(rowColor, light ? '#66000000' : '#4dffffff')
    readonly property color focusedSecondary: '#999999'
    visible: opened || reveal > 0
    enabled: opened
    property bool pointerEnabled: true
    property point lastPointer: Qt.point(-1, -1)
    property int currentSlot: 0
    property int direction: 1
    property real titleMix: 1
    // Elapsed ms to the observed travel on both push and pop, in the 200 px slide.
    readonly property var travelTiming: Motion.timingForSamples(
        [0, 28, 78, 117, 192, 297, 412, 478, 528, 578, 650],
        [0, .03, .13, .25, .50, .75, .90, .95, .975, .99, 1])
    readonly property real progress: Motion.progressAt(travelTiming, titleMix)
    property int heldIndex: -1
    readonly property bool transitioning: slide.running
    property int pendingKey: 0
    signal deferredKeyReady(int key)
    readonly property var currentPanel: currentSlot === 0 ? first : second
    readonly property var otherPanel: currentSlot === 0 ? second : first
    readonly property var page: currentPanel.page
    readonly property bool showGlobe: page.illustration === 'globe' || currentPanel.selection.illustration === 'globe'
    readonly property alias illustration: deviceBox
    readonly property int index: currentPanel.rowIndex
    signal hovered(int row)
    signal clicked(int row)

    function reset() {
        slide.stop();
        heldIndex = -1;
        pendingKey = 0;
        currentSlot = 0;
        titleMix = 1;
        first.clear();
        second.clear();
    }
    function present(id, model, selected, dir, savedOffset) {
        if (id === currentPanel.pageId || !dir || !currentPanel.pageId) {
            currentPanel.populate(id, model, selected, savedOffset);
            return;
        }
        heldIndex = -1;
        slide.stop();
        pendingKey = 0;
        var nextSlot = 1 - currentSlot;
        currentPanel.departingFromPress = dir > 0;
        otherPanel.departingFromPress = false;
        direction = dir;
        titleMix = 0;
        slide.startedAt = Date.now();
        otherPanel.populate(id, model, selected, savedOffset);
        currentSlot = nextSlot;
        slide.start();
    }
    function selectRow(n) {
        if (index !== n) heldIndex = -1;
        currentPanel.selectRow(n);
    }
    function holdRow() {
        if (opened && !transitioning && !currentPanel.selection.readOnly) heldIndex = index;
    }
    function iconSourceFor(id) {
        var shown = appArt.shown;
        return shown.app && shown.app.id === id ? shown.iconSource : '';
    }
    function releaseRow() {
        var activate = opened && heldIndex >= 0 && heldIndex === index;
        heldIndex = -1;
        return activate;
    }
    onOpenedChanged: if (!opened) { heldIndex = -1; pendingKey = 0; appearanceFade.stop(); }

    // The ink switches on selection. Drive the surface by elapsed time even if the TV skips a frame.
    Timer {
        id: appearanceFade
        interval: 1; repeat: true
        property real mix: 0
        property real fromMix: 0
        property double startedAt: 0
        readonly property var timing: Motion.timingForSamples(
            [0, 35, 74, 111, 167, 246, 329, 381, 440, 500],
            [0, .01, .10, .25, .50, .75, .90, .95, .99, 1])
        function begin(toLight) {
            fromMix = running ? mix : (toLight ? 0 : 1);
            mix = fromMix;
            startedAt = Date.now();
            start();
        }
        onTriggered: {
            var t = (Date.now() - startedAt) / timing.duration;
            if (t >= 1 || t < 0) { stop(); return; }
            mix = fromMix + ((view.light ? 1 : 0) - fromMix) * Motion.progressAt(timing, t);
        }
    }

    Timer {
        id: slide
        interval: 1; repeat: true
        property double startedAt: 0
        onTriggered: {
            var elapsed = Date.now() - startedAt;
            view.titleMix = elapsed < 0 ? 1 : Math.min(1, elapsed / view.travelTiming.duration);
            if (view.titleMix === 1) {
                stop();
                view.otherPanel.clear();
                var key = view.pendingKey;
                view.pendingKey = 0;
                if (key && view.opened) view.deferredKeyReady(key);
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        opacity: view.opened ? 1 : view.reveal
        color: view.baseColor
    }
    Rectangle {
        id: deviceBox
        x: 255; y: 237; width: 540; height: 540; radius: 115
        visible: !view.showGlobe
        antialiasing: true; opacity: view.reveal * (1 - appArt.presence)
        color: view.illustrationColor
        Text {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -1
            anchors.verticalCenterOffset: -8
            visible: Style.sfPro
            text: visible ? '\uf8ff' : ''
            color: view.baseColor
            // Rasterize the locally installed outline at 4K density before scaling it to the box.
            font.family: Style.font; font.pixelSize: 512; scale: 0.36
            renderType: Text.NativeRendering
            layer.enabled: visible
            layer.smooth: true
            layer.mipmap: true
        }
        Image {
            visible: !Style.sfPro
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -12
            width: 122; height: 148
            source: visible ? 'icons/settings-apple-mark.png' : ''
            fillMode: Image.PreserveAspectFit; smooth: true
            layer.enabled: visible
            layer.effect: ColorOverlay { color: view.baseColor }
        }
    }
    SettingsAppArtwork {
        id: appArt
        anchors.centerIn: deviceBox
        width: 400; height: 240
        opacity: view.reveal * presence
        requested: view.opened ? (view.page.appArtwork || view.currentPanel.selection.appArtwork || null) : null
    }
    Canvas {
        visible: view.showGlobe; opacity: view.reveal
        property color ink: view.illustrationColor
        onInkChanged: requestPaint()
        x: 279; y: 262; width: 492; height: 492
        // Meridians and parallels share the same circular boundary.
        onPaint: {
            var ctx = getContext('2d');
            ctx.clearRect(0, 0, width, height);
            ctx.save(); ctx.scale(width / 100, height / 100);
            ctx.strokeStyle = ink; ctx.lineWidth = 3.15; ctx.lineCap = 'round';
            ctx.beginPath(); ctx.arc(50, 50, 48, 0, 2 * Math.PI); ctx.stroke();
            ctx.beginPath(); ctx.ellipse(27.5, 2, 45, 96); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(50, 2); ctx.lineTo(50, 98);
            ctx.moveTo(2, 50); ctx.lineTo(98, 50);
            ctx.moveTo(16, 16); ctx.bezierCurveTo(34, 30, 66, 30, 84, 16);
            ctx.moveTo(16, 84); ctx.bezierCurveTo(34, 70, 66, 70, 84, 84);
            ctx.stroke(); ctx.restore();
        }
    }
    SettingsPage { id: first; host: view; slot: 0 }
    SettingsPage { id: second; host: view; slot: 1 }
}
