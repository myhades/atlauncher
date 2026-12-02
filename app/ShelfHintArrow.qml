import QtQuick 2.9
import "ShelfMotion.js" as Motion

ShaderEffect {
    width: 54; height: 21
    property var background
    property real sceneY: 0
    property variant frostA: background.back.frost
    property variant frostB: background.front.frost
    property real shiftA: background.back.pictureShift
    property real shiftB: background.front.pictureShift
    property real lightA: background.back.brightness
    property real lightB: background.front.brightness
    property real fade: background.mix
    property real direction: background.pageDirection
    property real edge: background.pageEdge
    fragmentShader: "
        varying highp vec2 qt_TexCoord0;
        uniform sampler2D frostA;
        uniform sampler2D frostB;
        uniform highp float sceneY;
        uniform highp float shiftA;
        uniform highp float shiftB;
        uniform highp float direction;
        uniform highp float edge;
        uniform lowp float fade;
        uniform lowp float lightA;
        uniform lowp float lightB;
        uniform lowp float qt_Opacity;
        " + Motion.sampling + "
        void main() {
            highp vec2 p = qt_TexCoord0 * vec2(54.0, 21.0);
            highp vec2 uv = (vec2(933.0, sceneY) + p) / vec2(1920.0, 1080.0);
            lowp vec3 a = texture2D(frostA, shelfUV(uv, shiftA)).rgb * lightA;
            lowp vec3 b = texture2D(frostB, shelfUV(uv, shiftB)).rgb * lightB;
            lowp vec3 art = mix(a, b, shelfBlend(uv.x, fade, edge, direction));
            lowp vec3 tint = mix(vec3(0.53), art, 0.22);
            highp vec2 v = vec2(abs(p.x - 27.0), p.y - 5.0);
            highp vec2 arm = vec2(24.0, 9.0);
            highp float dist = length(v - arm * clamp(dot(v,arm) / dot(arm,arm), 0.0, 1.0));
            lowp float alpha = 0.65 * qt_Opacity * clamp(3.5 - dist, 0.0, 1.0);
            gl_FragColor = vec4(tint, 1.0) * alpha;
        }"
}
