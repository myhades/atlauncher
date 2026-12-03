import QtQuick 2.9
import "."
import "MenuBlur.js" as MenuBlur
import "GlassLighting.js" as Lighting

Item {
    id: dialog
    property Item sceneSource
    property bool lightAppearance: false
    property real blurScale: 1
    property real refraction: 5
    property real reveal: 0
    property real zoom: 0.93
    property bool showFocus: false
    property var acceptAction: null
    property bool prepared: false
    property var notices: []
    property string heading: ""
    property string message: ""
    property string actionLabel: ""
    property string actionRole: "normal"
    property bool shown: false
    property int choice: 0
    readonly property bool singleButton: actionRole === "notice"
    readonly property bool blocking: prepared || motion.running
    readonly property bool active: blocking || veilMotion.running
    visible: active

    function prepare(title, detail, action, role, callback) {
        settle.stop();
        heading = title;
        message = detail;
        actionLabel = action;
        actionRole = role;
        showFocus = false;
        choice = 0;
        acceptAction = callback;
        prepared = true;
    }
    function alert(title, detail) {
        if ((prepared && singleButton && heading === title && message === detail) ||
            notices.some(function (n) { return n.title === title && n.detail === detail; })) return;
        notices = notices.concat([{title: title, detail: detail}]);
        showNextNotice();
    }
    function showNextNotice() {
        if (active || !notices.length) return;
        var next = notices[0];
        notices = notices.slice(1);
        prepare(next.title, next.detail, Ui.text('OK'), 'notice', null);
        present(false);
    }
    onActiveChanged: if (!active && notices.length) Qt.callLater(showNextNotice)
    function present(afterMenu) {
        if (!prepared || shown || settle.running) return;
        settle.interval = afterMenu ? 210 : 350;
        settle.start();
    }
    function dismiss(accept) {
        var callback = shown && accept && choice === 1 ? acceptAction : null;
        settle.stop();
        initialFocus.stop();
        shown = false;
        acceptAction = null;
        prepared = false;
        if (callback) callback();
    }
    onChoiceChanged: if (shown) { initialFocus.stop(); showFocus = true; }
    onShownChanged: {
        motion.stop();
        fade.to = shown ? 1 : 0;
        fade.duration = shown ? 255 : 170;
        sizeChange.to = shown ? 1 : 0.93;
        sizeChange.duration = shown ? 258 : 170;
        motion.start();
        if (shown) initialFocus.restart();
    }
    ParallelAnimation {
        id: motion
        NumberAnimation { id: fade; target: dialog; property: "reveal"; easing.type: Easing.Bezier; easing.bezierCurve: [0.38,0,0.27,1,1,1] }
        NumberAnimation { id: sizeChange; target: dialog; property: "zoom"; easing.type: Easing.OutCubic }
    }
    Timer { id: initialFocus; interval: 275; onTriggered: dialog.showFocus = true }
    Timer { id: settle; interval: 210; onTriggered: if (dialog.prepared) dialog.shown = true }

    Rectangle {
        id: veil
        anchors.fill: parent
        color: "black"
        opacity: dialog.prepared ? 0.45 : 0
        Behavior on opacity { NumberAnimation { id: veilMotion; duration: 650; easing.type: Easing.Bezier; easing.bezierCurve: [0.25,0.04,0.24,1,1,1] } }
    }
    MouseArea {
        anchors.fill: parent
        enabled: dialog.active
        acceptedButtons: Qt.AllButtons
        onClicked: if (mouse.button === Qt.RightButton) dialog.dismiss(false)
        onWheel: wheel.accepted = true
    }

    Item {
        id: panel
        anchors.centerIn: parent
        width: dialog.singleButton ? 502 : 608; height: content.y + content.height + 30
        // Prepare the text atlas and live sample during the dimmer and menu handoff.
        // Under one output code value, the panel is visually transparent but participates in Qt's render pass.
        opacity: dialog.prepared ? Math.max(0.002, dialog.reveal) : dialog.reveal
        scale: dialog.zoom; transformOrigin: Item.Center
        GlassSample {
            id: sample
            blurScale: dialog.blurScale
            readonly property int bleed: Math.ceil(34 * blurScale + Math.abs(dialog.refraction) + 3)
            kernel: MenuBlur.dialogShader
            sceneSource: dialog.blocking ? dialog.sceneSource : null
            captureRect: Qt.rect(panel.x - bleed, panel.y - bleed, panel.width + 2 * bleed, panel.height + 2 * bleed)
        }
        // Only the backdrop is filtered. Text and button edges render at window resolution.
        ShaderEffect {
            anchors.fill: parent
            property variant source: sample
            property variant sharp: sample.sharp
            property real blurScale: sample.blurScale
            property real bend: dialog.refraction
            property size sizePx: Qt.size(width, height)
            property real bleed: sample.bleed
            property real zoom: panel.scale
            property real dimmer: veil.opacity
            property real tintLevel: dialog.lightAppearance ? 0.94 : 0.102
            fragmentShader: "
                varying highp vec2 qt_TexCoord0;
                uniform sampler2D source;
                uniform sampler2D sharp;
                uniform highp float blurScale;
                uniform highp float bend;
                uniform highp vec2 sizePx;
                uniform highp float bleed;
                uniform highp float zoom;
                uniform lowp float dimmer;
                uniform lowp float tintLevel;
                uniform lowp float qt_Opacity;
                " + MenuBlur.dialogShader + Lighting.shader + "
                void main() {
                    highp vec2 halfSize = sizePx * 0.5;
                    highp vec2 p = (qt_TexCoord0 - 0.5) * sizePx;
                    const highp float corner = 48.0;
                    highp vec2 q = abs(p) - halfSize + corner;
                    highp float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
                    lowp float a = clamp(0.5 - d, 0.0, 1.0) * qt_Opacity;
                    if (a <= 0.0) { gl_FragColor = vec4(0.0); return; }
                    highp vec2 normal = glassNormal(q, sign(p));
                    highp vec2 extent = sizePx + 2.0 * bleed;
                    highp float depth = max(-d, 0.0);
                    highp vec2 uv = 0.5 + zoom * (p - normal * glassBend(depth, 10.0, bend)) / extent;
                    lowp vec3 ground = blurMenu(uv, vec2(0.0, blurScale / extent.y));
                    ground = panelGlass(ground, sharp, uv, normal, depth);
                    lowp vec3 body = mix(ground * (1.0 - dimmer), vec3(tintLevel), 0.54);
                    gl_FragColor = vec4(clamp(body, 0.0, 1.0) * a, a);
                }"
        }
        Column {
            id: content
            x: dialog.singleButton ? 31 : 32; y: 44; width: parent.width - 2 * x
            spacing: 16
            Text {
                x: dialog.singleButton ? 16 : 0; width: parent.width - 2 * x
                horizontalAlignment: dialog.singleButton ? Text.AlignLeft : Text.AlignHCenter
                font.family: Style.face(text); font.pixelSize: 32; font.weight: Font.Bold
                color: dialog.lightAppearance ? 'black' : 'white'; text: dialog.heading; textFormat: Text.PlainText
                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            }
            Text {
                x: dialog.singleButton ? 16 : 0; width: parent.width - 2 * x
                horizontalAlignment: dialog.singleButton ? Text.AlignLeft : Text.AlignHCenter
                font.family: Style.face(text); font.pixelSize: 25; font.weight: Font.Medium
                color: dialog.lightAppearance ? '#373737' : Qt.rgba(1, 1, 1, 0.65); text: dialog.message; textFormat: Text.PlainText
                wrapMode: Text.Wrap
            }
            Row {
                width: parent.width; spacing: 16; topPadding: 21
                Repeater {
                    model: dialog.singleButton ? [dialog.actionLabel] : [Ui.text("Cancel"), dialog.actionLabel]
                    delegate: Item {
                        id: button
                        readonly property bool action: index === 1
                        readonly property bool neutral: !action || dialog.actionRole === "normal"
                        readonly property color accent: dialog.actionRole === "destructive" ? "#ff4245" : "#0091ff"
                        readonly property color ink: dialog.actionRole === "destructive" ? (dialog.lightAppearance ? "#891b20" : "#ff4f53")
                                                                                         : (dialog.lightAppearance ? "#003d72" : "#00aeff")
                        readonly property bool highlighted: dialog.showFocus && dialog.choice === index
                        readonly property real emphasis: focusMotion.progress
                        TimedBlend {
                            id: focusMotion
                            active: button.highlighted
                            animated: dialog.shown
                            inMs: 96; outMs: 200
                        }
                        width: dialog.singleButton ? content.width : (content.width - 16) / 2; height: 66
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width + 8 * button.emphasis
                            height: parent.height + 8 * button.emphasis
                            radius: height / 2; antialiasing: true
                            color: button.neutral ? Qt.rgba(1,1,1,0.10) : Qt.rgba(button.accent.r,button.accent.g,button.accent.b,0.20)
                            Rectangle {
                                anchors.fill: parent; radius: parent.radius; antialiasing: true
                                color: button.neutral ? "white" : button.accent
                                opacity: button.emphasis
                            }
                        }
                        Text {
                            anchors.centerIn: parent; text: modelData
                            font.family: Style.face(text); font.pixelSize: 29; font.weight: Font.DemiBold
                            scale: 1 + 0.025 * button.emphasis
                            color: {
                                var idle = button.neutral ? (dialog.lightAppearance ? Qt.rgba(0,0,0,1) : Qt.rgba(1,1,1,1)) : button.ink;
                                var on = button.neutral ? 0 : 1;
                                return Qt.rgba(idle.r + (on-idle.r) * button.emphasis,
                                               idle.g + (on-idle.g) * button.emphasis,
                                               idle.b + (on-idle.b) * button.emphasis, 1);
                            }
                        }
                        MouseArea {
                            anchors.fill: parent; enabled: dialog.shown; hoverEnabled: true
                            onPositionChanged: dialog.choice = index
                            onClicked: { dialog.choice = index; dialog.dismiss(index === 1); }
                        }
                    }
                }
            }
        }
    }
}
