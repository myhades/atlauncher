import QtQuick 2.9
import "ShelfMotion.js" as Motion
import "GlassLighting.js" as Lighting

/* Liquid Glass, as one fragment shader over the two backdrop scenes (back + front, crossfading by `fade`): the slab
   magnifies the sharp art a little (mag); within `band` px of its rounded rim the picture bends further inward,
   so lines bow where they cross the edge; the body fades to the frost over `edge` px;
   the art's own colour tints it; light from the top left catches the rim (a sharp highlight, a weaker reflection
   at the bottom right), with light and shade fading inward from the rim across the bevel.
   frosted = 1: the body and rim are all frost, as the backdrop behind is (the grid, the sectioned shelf); in
   between while that frost fades in. liquid = 0: a plain clear edge
   magnified 3.5% with a hairline glint, as with Liquid Glass off in Settings. All per pixel, every frame. */
ShaderEffect {
    id: glass
    // Screen position of this glass (the art inside lines up with the backdrop behind it).
    property real screenX: x
    property real screenY: y
    property real sampleScale: 1
    property variant sharpA
    property variant frostA
    property variant sharpB
    property variant frostB
    property real lightA: 1
    property real lightB: 1
    property real shiftA: 0
    property real shiftB: 0
    property real pageDirection: 0
    property real pageEdge: 0
    property real fade: 0
    property real radius: 66
    property real rightRadius: radius
    property real edge: 36
    property real liquid: 1
    property real bodyFrost: 0.55
    property color bodyTint: 'transparent'
    // Optional crop of the composited shelf in the glass's own bounds.
    property Item rimSource
    readonly property variant rimTexture: rimSource || sharpB
    readonly property bool hasRimSource: !!rimSource
    property bool showRim: true
    property bool capsuleHighlights: false
    property real frosted: 0
    property real dark: 0
    property real band: 18
    property real bend: 51
    property real mag: 1

    property size px: Qt.size(width, height)
    property point origin: Qt.point(screenX, screenY)

    blending: true
    fragmentShader: "
        varying highp vec2 qt_TexCoord0;
        uniform lowp float qt_Opacity;
        uniform sampler2D sharpA;
        uniform sampler2D frostA;
        uniform sampler2D sharpB;
        uniform sampler2D frostB;
        uniform lowp float fade;
        uniform highp float pageDirection;
        uniform highp float pageEdge;
        uniform highp vec2 px;
        uniform highp vec2 origin;
        uniform highp float sampleScale;
        uniform highp float radius;
        uniform highp float rightRadius;
        uniform highp float edge;
        uniform lowp float liquid;
        uniform lowp float bodyFrost;
        uniform lowp vec4 bodyTint;
        uniform sampler2D rimTexture;
        uniform bool hasRimSource;
        uniform bool showRim;
        uniform bool capsuleHighlights;
        uniform lowp float frosted;
        uniform lowp float dark;
        uniform highp float band;
        uniform highp float bend;
        uniform highp float mag;

        uniform lowp float lightA;
        uniform lowp float lightB;
        uniform highp float shiftA;
        uniform highp float shiftB;
        " + Motion.sampling + Lighting.shader + "
        const highp vec2 SCREEN = vec2(1920.0, 1080.0);

        lowp vec3 blendScenes(lowp vec3 a, lowp vec3 b, highp float x) {
            return mix(a * lightA, b * lightB, shelfBlend(x, fade, pageEdge, pageDirection));
        }
        lowp vec3 sharpAt(highp vec2 s) {
            highp vec2 uv = clamp(s / SCREEN, 0.0, 1.0);
            return blendScenes(texture2D(sharpA, shelfUV(uv, shiftA)).rgb, texture2D(sharpB, shelfUV(uv, shiftB)).rgb, uv.x);
        }
        lowp vec3 frostAt(highp vec2 s) {
            highp vec2 uv = clamp(s / SCREEN, 0.0, 1.0);
            return blendScenes(texture2D(frostA, shelfUV(uv, shiftA)).rgb, texture2D(frostB, shelfUV(uv, shiftB)).rgb, uv.x);
        }

        void main() {
            highp vec2 p = qt_TexCoord0 * px;
            highp vec2 c = px * 0.5;
            // Rounded-rectangle distance: negative inside; n = outward normal.
            highp float r = p.x < c.x ? radius : rightRadius;
            highp vec2 q = abs(p - c) - (c - vec2(r));
            highp float dist = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
            highp vec2 n = glassNormal(q, sign(p - c));
            lowp float alpha = clamp(0.5 - dist, 0.0, 1.0);
            if (alpha <= 0.0) { gl_FragColor = vec4(0.0); return; }
            highp float d = max(0.0, -dist);              // depth inside the rim, px

            highp vec2 s = origin + p * sampleScale;                     // screen point under this pixel
            highp vec2 center = origin + c * sampleScale;
            highp vec2 ray;
            if (liquid > 0.5) {
                highp vec2 m = center + (s - center) / mag;
                ray = m - n * glassBend(d, band, bend) * sampleScale;
            } else {
                ray = center + (s - center) / 1.035;
            }
            lowp vec3 col = sharpAt(ray);
            lowp vec3 fr = frostAt(mix(s, ray, liquid * frosted));
            lowp vec3 transmitted = mix(col, fr, frosted);
            lowp float body = mix(bodyFrost * smoothstep(0.0, edge, d), 1.0, frosted);
            col = mix(col, fr, body);
            // The art's own colour, from the frost at the glass centre (the web version's average-colour tint).
            col = mix(col, frostAt(center), 0.14);
            col = mix(col, vec3(0.0), dark);
            col = col * (1.0 - bodyTint.a) + bodyTint.rgb;

            if (showRim && liquid > 0.5) {
                if (hasRimSource && d < glassLipDepth)
                    transmitted = texture2D(rimTexture, clamp((ray - origin) / (px * sampleScale), 0.0, 1.0)).rgb;
                if (capsuleHighlights) {
                    // The profile pill has two narrow reflections across the flats, tapering around each end.
                    highp float along = smoothstep(r, 1.65*r, min(p.x, px.x-p.x));
                    highp float facing = smoothstep(0.43, 0.99, abs(n.y));
                    highp float lip = 1.0 - smoothstep(1.0, 2.1, d);
                    lowp float luminance = dot(transmitted, vec3(0.2126, 0.7152, 0.0722));
                    lowp float exposure = smoothstep(0.17, 0.83, luminance);
                    lowp float strength = n.y < 0.0 ? mix(0.77, 0.48, exposure) : mix(0.67, 0.72, exposure);
                    lowp vec3 lit = glassRim(col, transmitted * (1.0-dark), vec2(0.0, sign(n.y)), d, 0.0);
                    col = mix(col, lit, strength * facing * mix(0.76, 1.0, along) * lip);
                } else {
                    col = glassRim(col, transmitted * (1.0 - dark), n, d, 0.0);
                }
            } else if (showRim) {
                highp float lit = max(dot(n, vec2(-0.707107)), 0.0);
                col += vec3(0.05 * (1.0 - smoothstep(0.0, px.y * 0.4, p.y)));
                lowp float hair = 1.0 - smoothstep(0.75, 1.75, d);
                col += vec3(hair * mix(0.04, 0.34, lit));
            }
            gl_FragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * alpha * qt_Opacity;
        }
    "
}
