import QtQuick 2.9
import "."
import "MenuBlur.js" as MenuBlur

Item {
    id: dialog
    property Item sceneSource
    property real reveal: 0
    property real zoom: 0.93
    property bool showFocus: false
    property var acceptAction: null
    property string heading: ""
    property string message: ""
    property string actionLabel: ""
    property string actionRole: "normal"
    property bool shown: false
    property int choice: 0
    readonly property bool blocking: !!acceptAction || motion.running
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
    }
    function present(afterMenu) {
        if (!acceptAction || shown || settle.running) return;
        settle.interval = afterMenu ? 210 : 350;
        settle.start();
    }
    function dismiss(accept) {
        var callback = shown && accept && choice === 1 ? acceptAction : null;
        settle.stop();
        initialFocus.stop();
        shown = false;
        acceptAction = null;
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
    Timer { id: settle; interval: 210; onTriggered: if (dialog.acceptAction) dialog.shown = true }

    Rectangle {
        id: veil
        anchors.fill: parent
        color: "black"
        opacity: dialog.acceptAction ? 0.45 : 0
        Behavior on opacity { NumberAnimation { id: veilMotion; duration: 650; easing.type: Easing.Bezier; easing.bezierCurve: [0.25,0.04,0.24,1,1,1] } }
    }
    MouseArea {
        anchors.fill: parent
        enabled: dialog.blocking
        acceptedButtons: Qt.AllButtons
        onClicked: if (mouse.button === Qt.RightButton) dialog.dismiss(false)
        onWheel: wheel.accepted = true
    }

    Item {
        id: panel
        anchors.centerIn: parent
        width: 608; height: content.height + 64
        // Prepare the text atlas and live sample during the dimmer and menu handoff.
        // Under one output code value, the panel is visually transparent but participates in Qt's render pass.
        opacity: dialog.acceptAction ? Math.max(0.002, dialog.reveal) : dialog.reveal
        scale: dialog.zoom; transformOrigin: Item.Center
        GlassSample {
            id: sample
            readonly property int bleed: 24
            sceneSource: dialog.blocking ? dialog.sceneSource : null
            captureRect: Qt.rect(panel.x - bleed, panel.y - bleed, panel.width + 2 * bleed, panel.height + 2 * bleed)
        }
        // Only the backdrop is filtered. Text and button edges render at window resolution.
        ShaderEffect {
            anchors.fill: parent
            property variant source: sample
            property size sizePx: Qt.size(width, height)
            property real bleed: sample.bleed
            property real zoom: panel.scale
            property real dimmer: veil.opacity
            fragmentShader: "
                varying highp vec2 qt_TexCoord0;
                uniform sampler2D source;
                uniform highp vec2 sizePx;
                uniform highp float bleed;
                uniform highp float zoom;
                uniform lowp float dimmer;
                uniform lowp float qt_Opacity;
                " + MenuBlur.shader + "
                void main() {
                    highp vec2 halfSize = sizePx * 0.5;
                    highp vec2 p = (qt_TexCoord0 - 0.5) * sizePx;
                    const highp float corner = 48.0;
                    highp vec2 q = abs(p) - halfSize + corner;
                    highp float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
                    lowp float a = clamp(0.5 - d, 0.0, 1.0) * qt_Opacity;
                    if (a <= 0.0) { gl_FragColor = vec4(0.0); return; }
                    highp vec2 normal = sign(p) * max(q, 0.001);
                    normal /= max(length(normal), 0.001);
                    highp vec2 extent = sizePx + 2.0 * bleed;
                    highp vec2 uv = 0.5 + (p * zoom - normal * (5.0 * smoothstep(-10.0, 0.0, d))) / extent;
                    lowp vec3 ground = blurMenu(uv, vec2(0.0, 1.0 / extent.y));
                    lowp vec3 body = mix(ground * (1.0 - dimmer), vec3(0.102), 0.54);
                    body += 0.075 * smoothstep(-1.75, 0.0, d);
                    gl_FragColor = vec4(body * a, a);
                }"
        }
        Column {
            id: content
            x: 32; y: 32; width: parent.width - 64
            spacing: 18
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                font.family: Style.face(text); font.pixelSize: 32; font.weight: Font.DemiBold
                color: "white"; text: dialog.heading; textFormat: Text.PlainText
                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                font.family: Style.face(text); font.pixelSize: 24
                color: "#d1d3da"; text: dialog.message; textFormat: Text.PlainText
                wrapMode: Text.Wrap
            }
            Row {
                width: parent.width; spacing: 16; topPadding: 12
                Repeater {
                    model: [Ui.text("Cancel"), dialog.actionLabel]
                    delegate: Item {
                        id: button
                        readonly property bool action: index === 1
                        readonly property bool neutral: !action || dialog.actionRole === "normal"
                        readonly property color accent: dialog.actionRole === "destructive" ? "#ff4245" : "#0091ff"
                        readonly property color ink: dialog.actionRole === "destructive" ? "#ff4f53" : "#00aeff"
                        readonly property bool highlighted: dialog.showFocus && dialog.choice === index
                        property real emphasis: 0
                        onHighlightedChanged: focusMotion.begin(highlighted)
                        Timer {
                            id: focusMotion
                            interval: 8; repeat: true
                            property double startedAt
                            property real startAmount
                            property real targetAmount
                            property real durationMs
                            function begin(gain) {
                                startAmount = button.emphasis;
                                targetAmount = gain ? 1 : 0;
                                durationMs = (gain ? 96 : 200) * Math.abs(targetAmount - startAmount);
                                if (!dialog.shown || durationMs < 1) {
                                    stop();
                                    button.emphasis = targetAmount;
                                    return;
                                }
                                startedAt = Date.now();
                                restart();
                            }
                            onTriggered: {
                                var t = Math.max(0, Math.min(1, (Date.now() - startedAt) / durationMs));
                                var eased = (1 - Math.cos(Math.PI * t)) / 2;
                                button.emphasis = startAmount + (targetAmount - startAmount) * eased;
                                if (t >= 1) stop();
                            }
                        }
                        width: (content.width - 16) / 2; height: 66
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
                            font.family: Style.face(text); font.pixelSize: 26; font.weight: Font.Medium
                            scale: 1 + 0.025 * button.emphasis
                            color: {
                                var idle = button.neutral ? Qt.rgba(1,1,1,1) : button.ink;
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
