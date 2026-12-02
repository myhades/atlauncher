import QtQuick 2.9
import "."

PagerGlass {
    width: 54; height: 21
    property var background
    backdrop: background
    dark: 0 // The arrow applies its own charcoal tint to the sampled glass.
    radius: 0
    opacity: 0.65

    // Shade the same glass as the pager first, then cut the chevron out of that result.
    layer.enabled: true
    layer.effect: ShaderEffect {
        fragmentShader: "
            varying highp vec2 qt_TexCoord0;
            uniform sampler2D source;
            uniform lowp float qt_Opacity;
            void main() {
                lowp vec3 glass = mix(texture2D(source, qt_TexCoord0).rgb, vec3(0.22), 0.43);
                lowp float peak = max(glass.r, max(glass.g, glass.b));
                lowp float chroma = peak - min(glass.r, min(glass.g, glass.b));
                lowp float lift = max(0.0, 0.40 - peak) * (1.0 - smoothstep(0.025, 0.18, chroma));
                highp vec2 p = qt_TexCoord0 * vec2(54.0, 21.0);
                highp vec2 v = vec2(abs(p.x - 27.0), p.y - 5.0);
                highp vec2 arm = vec2(24.0, 9.0);
                highp float dist = length(v - arm * clamp(dot(v,arm) / dot(arm,arm), 0.0, 1.0));
                lowp float alpha = qt_Opacity * clamp(3.5 - dist, 0.0, 1.0);
                gl_FragColor = vec4(glass + vec3(lift), 1.0) * alpha;
            }"
    }
}
