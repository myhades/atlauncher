import QtQuick 2.9
import "."

// The settings surface covers the launcher immediately. Its controls can fade independently.
Item {
    id: view
    width: 1920
    height: 1080

    property bool opened: false
    property real reveal: 0
    visible: opened || reveal > 0
    enabled: opened
    property bool pointerEnabled: true
    property point lastPointer: Qt.point(-1, -1)
    property int currentSlot: 0
    property int arrivalSlot: 0
    property int direction: 1
    property real progress: 1
    property real titleMix: 1
    property int heldIndex: -1
    readonly property bool transitioning: slide.running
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
        currentSlot = arrivalSlot = 0;
        progress = titleMix = 1;
        first.clear();
        second.clear();
    }
    function present(id, model, selected, dir) {
        if (id === currentPanel.pageId || !dir || !currentPanel.pageId) {
            currentPanel.populate(id, model, selected);
            return;
        }
        heldIndex = -1;
        // A Back press during entry can use the two pages already on screen.
        var reverse = slide.running && otherPanel.pageId === id;
        slide.stop();
        var nextSlot = 1 - currentSlot;
        currentPanel.departingFromPress = dir > 0;
        otherPanel.departingFromPress = false;
        if (!reverse) {
            direction = dir;
            arrivalSlot = nextSlot;
            progress = titleMix = 0;
        }
        otherPanel.populate(id, model, selected);
        currentSlot = nextSlot;
        travel.to = titleFade.to = nextSlot === arrivalSlot ? 1 : 0;
        travel.duration = titleFade.duration = Math.max(1, Math.round(650 * Math.abs(titleFade.to - titleMix)));
        slide.start();
    }
    function selectRow(n) {
        if (index !== n) heldIndex = -1;
        currentPanel.rowIndex = n;
    }
    function holdRow() {
        if (opened && !transitioning) heldIndex = index;
    }
    function releaseRow() {
        var activate = opened && heldIndex >= 0 && heldIndex === index;
        heldIndex = -1;
        return activate;
    }
    onOpenedChanged: if (!opened) heldIndex = -1

    ParallelAnimation {
        id: slide
        NumberAnimation {
            id: travel; target: view; property: 'progress'
            easing.type: Easing.Bezier
            easing.bezierCurve: [0.26, 0.12, 0.25, 0.975, 1.0, 1.0]
        }
        NumberAnimation { id: titleFade; target: view; property: 'titleMix' }
        onStopped: {
            if (view.progress === (view.currentSlot === view.arrivalSlot ? 1 : 0)) view.otherPanel.clear();
        }
    }

    Rectangle {
        anchors.fill: parent
        opacity: view.opened ? 1 : view.reveal
        gradient: Gradient {
            GradientStop { position: 0; color: '#222428' }
            GradientStop { position: 1; color: '#121418' }
        }
    }
    Rectangle {
        id: deviceBox
        x: 255; y: 237; width: 540; height: 540; radius: 115
        visible: !view.showGlobe
        antialiasing: true; opacity: view.reveal
        gradient: Gradient {
            GradientStop { position: 0; color: '#60646a' }
            GradientStop { position: 1; color: '#474b51' }
        }
        Text {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -1
            anchors.verticalCenterOffset: -8
            visible: Style.sfPro
            text: visible ? '\uf8ff' : ''
            color: '#222429'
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
        }
    }
    Canvas {
        visible: view.showGlobe; opacity: view.reveal
        x: 279; y: 262; width: 492; height: 492
        // Meridians and parallels share the same circular boundary.
        onPaint: {
            var ctx = getContext('2d');
            ctx.clearRect(0, 0, width, height);
            ctx.save(); ctx.scale(width / 100, height / 100);
            ctx.strokeStyle = '#555960'; ctx.lineWidth = 3.15; ctx.lineCap = 'round';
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
