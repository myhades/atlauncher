import QtQuick 2.9
import "MenuBlur.js" as MenuBlur
import "GlassLighting.js" as Lighting

// Refract the live crop before either blur pass. The rim shares the unblurred lens image.
ShaderEffectSource {
    id: glass
    property Item sceneSource
    property string kernel: MenuBlur.shader
    property real blurScale: 1
    readonly property alias sharp: refracted
    property rect captureRect
    property rect lensRect   // On-screen panel bounds, relative to the capture.
    property real corner
    property real band
    property real bend
    sourceItem: sceneSource ? horizontal : null
    textureSize: Qt.size(Math.max(1, Math.ceil(captureRect.width / 2)), Math.max(1, Math.ceil(captureRect.height)))
    smooth: true; live: true; visible: false

    ShaderEffectSource {
        id: raw
        sourceItem: glass.sceneSource
        sourceRect: glass.captureRect
        textureSize: Qt.size(Math.max(1, Math.ceil(sourceRect.width)), Math.max(1, Math.ceil(sourceRect.height)))
        smooth: true; live: true; visible: false
    }
    ShaderEffect {
        id: lens
        width: glass.captureRect.width; height: glass.captureRect.height
        visible: false
        property variant source: raw
        property size extent: Qt.size(width, height)
        property point center: Qt.point(glass.lensRect.x + glass.lensRect.width / 2,
                                        glass.lensRect.y + glass.lensRect.height / 2)
        property size halfSize: Qt.size(glass.lensRect.width / 2, glass.lensRect.height / 2)
        property real corner: glass.corner
        property real band: glass.band
        property real bend: glass.bend
        fragmentShader: "
            varying highp vec2 qt_TexCoord0;
            uniform sampler2D source;
            uniform highp vec2 extent;
            uniform highp vec2 center;
            uniform highp vec2 halfSize;
            uniform highp float corner;
            uniform highp float band;
            uniform highp float bend;
            uniform lowp float qt_Opacity;
            " + Lighting.shader + "
            void main() {
                highp vec2 p = qt_TexCoord0 * extent - center;
                highp vec2 q = abs(p) - halfSize + corner;
                highp float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
                highp vec2 normal = glassNormal(q, sign(p));
                // The shallow convex body magnifies the scene; the lip turns it more sharply.
                highp vec2 body = p * (2.0 * bend / max(max(halfSize.x, halfSize.y), 1.0));
                highp vec2 shift = body * smoothstep(0.0, max(band, 0.01), -d)
                                 + normal * glassBend(abs(d), band, bend);
                gl_FragColor = texture2D(source, qt_TexCoord0 - shift / extent) * qt_Opacity;
            }"
    }
    ShaderEffectSource {
        id: refracted
        sourceItem: glass.sceneSource ? lens : null
        textureSize: raw.textureSize
        smooth: true; live: true; visible: false
    }
    ShaderEffect {
        id: horizontal
        width: glass.captureRect.width; height: glass.captureRect.height
        visible: false
        property variant source: refracted
        property real texel: glass.blurScale / raw.textureSize.width
        fragmentShader: "
            varying highp vec2 qt_TexCoord0;
            uniform sampler2D source;
            uniform highp float texel;
            uniform lowp float qt_Opacity;
            " + glass.kernel + "
            void main() { gl_FragColor = vec4(blurMenu(qt_TexCoord0, vec2(texel, 0.0)), 1.0) * qt_Opacity; }"
    }
}
