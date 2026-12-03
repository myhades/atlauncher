import QtQuick 2.9

ShaderEffect {
    property size viewport
    property real hiddenAbove
    property real hiddenBelow
    property bool fadeLeft
    property real leftCenter
    fragmentShader: "
        varying highp vec2 qt_TexCoord0;
        uniform sampler2D source;
        uniform highp vec2 viewport;
        uniform highp float hiddenAbove;
        uniform highp float hiddenBelow;
        uniform highp float leftCenter;
        uniform bool fadeLeft;
        uniform lowp float qt_Opacity;
        void main() {
            highp vec2 uv = qt_TexCoord0;
            highp vec2 p = uv * viewport;
            const highp float band = 56.0;
            highp float top = 1.0 - smoothstep(0.0, clamp(hiddenAbove, 0.001, band), p.y);
            highp float bottom = 1.0 - smoothstep(0.0, clamp(hiddenBelow, 0.001, band), viewport.y - p.y);
            highp float edge = max(top, bottom);
            lowp vec4 color = texture2D(source, uv);
            if (edge > 0.0) {
                highp vec2 d = 6.0 * edge / viewport;
                color *= 0.25;
                color += 0.125 * (texture2D(source, uv + vec2(d.x, 0.0)) + texture2D(source, uv - vec2(d.x, 0.0))
                                + texture2D(source, uv + vec2(0.0, d.y)) + texture2D(source, uv - vec2(0.0, d.y)));
                color += 0.0625 * (texture2D(source, uv + d) + texture2D(source, uv - d)
                                 + texture2D(source, uv + vec2(d.x, -d.y)) + texture2D(source, uv - vec2(d.x, -d.y)));
            }
            highp float alpha = 1.0 - edge; // Reveal the actual settings background under both sliding panels.
            if (fadeLeft) {
                highp float t = clamp((p.x - leftCenter + 56.0) / 112.0, 0.0, 1.0);
                alpha *= mix(t, smoothstep(0.0, 1.0, t), 0.2);
            }
            gl_FragColor = color * (alpha * qt_Opacity);
        }"
}
