import QtQuick 2.9
import QtGraphicalEffects 1.0
import "ShelfMotion.js" as Motion

/* One backdrop scene: the sharp art (decoded straight to 1920x1080) or a brand gradient, and its frost — the art
   shrunk to 192x108 on the GPU, blurred there, and drawn scaled up (the blur is a small pass whenever the art
   changes, nothing per frame; the picture is decoded only once). `sharp` and `frost` are textures for Glass. Art is assumed 16:9 (the bundled splashes and
   TMDB backdrops are), so the texture maps straight onto the screen. */
Item {
    id: layer
    width: 1920
    height: 1080

    property var scene: null
    property real progress: 1
    property int direction: 0
    property var backdrop
    property real dockOffset: 0
    readonly property bool paging: backdrop.pageDirection !== 0
    readonly property bool entering: backdrop.front === layer
    readonly property real offset: paging ? backdrop.pageOffset(entering) : dockOffset
    readonly property bool onRight: (backdrop.pageDirection > 0) === entering
    readonly property real clipLeft: paging && onRight ? width * backdrop.pageEdge : 0
    readonly property real clipRight: paging && !onRight ? width * backdrop.pageEdge : width
    readonly property real pictureShift: gradient ? 0 : offset / width
    function beginEntry(dir) {
        slide.stop();
        direction = dir;
        dockOffset = Motion.travel * dir;
        if (dir) slide.start();
    }
    NumberAnimation { id: slide; target: layer; property: "dockOffset"; to: 0; duration: Motion.slideMs; easing.type: Easing.OutExpo }
    property string src: ''
    property var gradient: null
    property color topColor: gradient ? gradient[0] : '#000'
    property color bottomColor: gradient ? gradient[1] : '#000'
    // 0..1: how much of the frost covers the sharp art (the grid, the sectioned shelf, Settings).
    property real frostLevel: 0
    // Hide the sharp art (Settings covers everything; only the frost texture is needed).
    property bool covered: false
    // Decoded size of the art (test: 3840x2160).
    property size artSize: Qt.size(1920, 1080)

    readonly property bool ready: gradient ? true : sharpImg.status === Image.Ready
    readonly property bool failed: !gradient && sharpImg.status === Image.Error
    // Apply a wall's tint and blur before blending it with the other scene.
    readonly property bool wall: !!scene && scene.style === 'row'
    readonly property real drawerFrost: wall ? 0 : backdrop.drawerProgress
    readonly property real brightness: wall ? 0.48 : 1 - 0.48 * drawerFrost
    readonly property variant sharp: wall ? frost : gradient ? gradTex : sharpImg
    readonly property variant frost: gradient ? gradTex : frostTex

    // Sharp art.
    Image {
        id: sharpImg
        anchors.fill: parent
        source: layer.gradient ? '' : layer.src
        sourceSize: layer.artSize
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        visible: !layer.gradient
    }

    // Gradient scenes: drawn small (a smooth gradient loses nothing) and scaled up, both as picture and as texture.
    Rectangle {
        id: gradSmall
        width: 192
        height: 108
        visible: !!layer.gradient
        gradient: Gradient {
            GradientStop { position: 0; color: layer.topColor }
            GradientStop { position: 0.78; color: layer.bottomColor }
        }
    }
    ShaderEffectSource { id: gradTex; sourceItem: gradSmall; hideSource: true; visible: false; smooth: true }

    // Keep the source image available as a texture. The composite below is its sole on-screen draw.
    ShaderEffectSource {
        id: smallTex
        sourceItem: sharpImg
        textureSize: Qt.size(192, 108)
        hideSource: true
        visible: false
        smooth: true
    }
    FastBlur {
        id: blurred
        width: 192
        height: 108
        source: smallTex
        radius: 40
        transparentBorder: false
        visible: !layer.gradient
    }
    ShaderEffectSource { id: frostTex; sourceItem: blurred; hideSource: true; visible: false; smooth: true }

    ShaderEffect {
        anchors.fill: parent
        visible: !layer.covered
        property variant sharpTex: layer.sharp
        property variant frostTex: layer.frost
        property real blurMix: Math.max(layer.frostLevel, layer.drawerFrost)
        property real light: layer.brightness
        property real dx: layer.pictureShift
        property real progress: layer.progress
        property real wipeDirection: layer.entering ? layer.backdrop.pageDirection : 0
        property real wipeEdge: layer.backdrop.pageEdge
        fragmentShader: "
            varying highp vec2 qt_TexCoord0;
            uniform lowp float qt_Opacity;
            uniform sampler2D sharpTex;
            uniform sampler2D frostTex;
            uniform lowp float blurMix;
            uniform lowp float light;
            uniform highp float dx;
            uniform lowp float progress;
            uniform highp float wipeDirection;
            uniform highp float wipeEdge;
            " + Motion.sampling + "
            void main() {
                highp vec2 uv = shelfUV(qt_TexCoord0, dx);
                lowp vec4 col = mix(texture2D(sharpTex, uv), texture2D(frostTex, uv), blurMix);
                col.rgb *= light;
                gl_FragColor = col * (qt_Opacity * shelfBlend(qt_TexCoord0.x, progress, wipeEdge, wipeDirection));
            }"
    }
}
