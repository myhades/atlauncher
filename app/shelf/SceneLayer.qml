import QtQuick 2.9
import "../home"
import "../ui"
import QtGraphicalEffects 1.0
import "ShelfMotion.js" as Motion

// Sharp art is decoded once. Blur a small GPU copy and share both textures with Glass.
Item {
    id: picture
    width: 1920
    height: 1080

    property var scene: null
    property real progress: 1
    property int direction: 0
    property var backdrop
    property real dockOffset: 0
    readonly property bool compositeWall: backdrop.wallDissolve && entering
    layer.enabled: compositeWall
    opacity: compositeWall ? progress : 1
    readonly property bool paging: backdrop.pageDirection !== 0
    readonly property bool entering: backdrop.front === picture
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
    NumberAnimation { id: slide; target: picture; property: "dockOffset"; to: 0; duration: Motion.slideMs; easing.type: Easing.OutExpo }
    property string src: ''
    property string shelfIcon: ''
    property color iconColor: '#3a3c46'
    readonly property Item artwork: shelfIcon && iconBackdrop.item ? iconBackdrop.item : sharpImg
    property var gradient: null
    property color topColor: gradient ? gradient[0] : '#000'
    property color bottomColor: gradient ? gradient[1] : '#000'
    // Settings applies its own overlay on the current drawer appearance.
    property real frostLevel: 0
    // Decoded size of the art (test: 3840x2160).
    property size artSize: Qt.size(1920, 1080)

    readonly property bool ready: shelfIcon ? !!iconBackdrop.item && (iconBackdrop.item.status === Image.Ready ||
                                               iconBackdrop.item.status === Image.Error) : !!gradient || sharpImg.status === Image.Ready
    readonly property bool failed: !shelfIcon && !gradient && sharpImg.status === Image.Error
    // Apply a wall's tint and blur before blending it with the other scene.
    readonly property bool wall: !!scene && scene.style === 'row'
    readonly property real drawerFrost: wall ? 0 : backdrop.gridFrost
    readonly property real brightness: wall ? 0.48 : 1 - (gradient ? 0.48 : 0.36) * backdrop.gridShade
    readonly property variant sharp: wall ? frost : gradient ? gradTex : posterFrost.item ? posterFrost.item.currentTexture : artwork
    readonly property variant frost: gradient ? gradTex : posterFrost.item ? posterFrost.item.texture : wallFrost
    readonly property variant thumbnail: gradient ? gradTex : smallTex

    // Sharp art.
    Loader {
        id: iconBackdrop
        anchors.fill: parent; visible: false
        active: !!picture.shelfIcon
        sourceComponent: IconTile {
            source: picture.shelfIcon; color: picture.iconColor; decorate: false
            iconHeight: 400; iconCenterY: 375
            layer.enabled: true
        }
    }
    Image {
        id: sharpImg
        anchors.fill: parent
        source: picture.gradient ? '' : picture.src
        sourceSize: picture.artSize
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        visible: !picture.gradient
    }

    // Gradient scenes: drawn small (a smooth gradient loses nothing) and scaled up, both as picture and as texture.
    Rectangle {
        id: gradSmall
        width: 192
        height: 108
        visible: !!picture.gradient
        gradient: Gradient {
            GradientStop { position: 0; color: picture.topColor }
            GradientStop { position: 0.78; color: picture.bottomColor }
        }
    }
    ShaderEffectSource { id: gradTex; sourceItem: gradSmall; hideSource: true; visible: false; smooth: true }

    // The hint samples a thumbnail; full-screen poster frost starts from the original art.
    ShaderEffectSource {
        id: smallTex
        sourceItem: picture.artwork
        textureSize: picture.wall ? Qt.size(192, 108) : Qt.size(128, 72)
        hideSource: true
        visible: false
        smooth: true
    }
    Loader {
        id: posterFrost
        anchors.fill: parent; visible: false
        active: (!!picture.src || !!picture.shelfIcon) && !picture.gradient && !picture.wall
        sourceComponent: DrawerBlur { scene: picture.artwork; original: picture.artwork; amount: picture.drawerFrost }
    }
    FastBlur {
        id: wallBlur
        width: 192; height: 108
        source: picture.wall ? smallTex : null
        radius: 40; transparentBorder: false; visible: false
    }
    ShaderEffectSource { id: wallFrost; sourceItem: picture.wall ? wallBlur : null; visible: false; smooth: true }

    ShaderEffect {
        anchors.fill: parent
        property variant sharpTex: picture.sharp
        property variant frostTex: picture.frost
        property real blurMix: picture.frostLevel
        property real light: picture.brightness
        property real dx: picture.pictureShift
        property real progress: picture.compositeWall ? 1 : picture.progress
        property real wipeDirection: picture.entering ? picture.backdrop.pageDirection : 0
        property real wipeEdge: picture.backdrop.pageEdge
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
    ShelfScrim {
        visible: picture.backdrop.wallDissolve && !(picture.scene && picture.scene.darkSettingsShelf)
        z: 1
    }
}
