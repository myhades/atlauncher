import QtQuick 2.9
import "."
import "ShelfMotion.js" as Motion

PosterViewport {
    id: face
    property var homeView
    property var scene: null
    property bool active: false
    readonly property bool wall: !!scene && scene.style === 'row'
    readonly property bool heading: !!scene && scene.style === 'carousel' && homeView.mode === 'home'
    height: 760
    z: active ? 1 : 0
    readonly property bool hasContent: !homeView.grid && (wall || heading || !!(scene && scene.mark))
    property real faceOpacity: active && hasContent ? 1 : 0
    opacity: paging && hasContent ? 1 : faceOpacity
    visible: opacity > 0 && !!pictureLayer && pictureLayer.visible
    enabled: active
    Behavior on faceOpacity { NumberAnimation { duration: Motion.fadeMs; easing.type: Easing.Bezier; easing.bezierCurve: Motion.fadeCurve } }
    signal cardHovered(int cardIndex)
    signal cardClicked(int cardIndex)

    readonly property int followedCard: active && wall && homeView.selected === homeView.shelfApp &&
        homeView.apps[homeView.shelfApp] && homeView.apps[homeView.shelfApp].id === scene.appId ?
        Math.min(homeView.card, scene.items.length - 1) : -1

    function stripPosition(index) { return -Math.max(0, index - 1) * (homeView.cardW + homeView.cardGap); }
    onFollowedCardChanged: {
        scroll.stop();
        if (followedCard >= 0 && strip.x !== stripPosition(followedCard)) {
            scroll.to = stripPosition(followedCard);
            scroll.start();
        }
    }
    function enter(next, layer) {
        scroll.stop();
        strip.x = next.style === 'row' ? stripPosition(Math.min(homeView.card, next.items.length - 1)) : 0;
        scene = next;
        pictureLayer = layer;
        active = true;
    }
    function cardAt(index) { return cards.itemAt(index); }

    Item {
        id: shelfMark
        readonly property bool flat: !!(face.scene && face.scene.flatMark)
        anchors.horizontalCenter: parent.horizontalCenter; y: 375 - height / 2
        height: flat ? 480 : 400; width: flat ? height * 5 / 3 : 780
        Image {
            id: markImage
            anchors.fill: parent
            source: face.scene && face.scene.mark || ''
            asynchronous: true; smooth: true; fillMode: Image.PreserveAspectFit
            visible: !shelfMark.flat
        }
        ShaderEffect {
            anchors.fill: parent
            visible: shelfMark.flat && markImage.status === Image.Ready
            property variant source: markImage
            // Key the unused left margin directly on the source texture. Solid gray metal
            // retains its own color; only pixels close to the matte need partial coverage.
            fragmentShader: "
                varying highp vec2 qt_TexCoord0;
                uniform sampler2D source;
                uniform lowp float qt_Opacity;
                void main() {
                    highp vec3 pixel = texture2D(source, qt_TexCoord0).rgb;
                    highp vec3 matte = texture2D(source, vec2(0.01, qt_TexCoord0.y)).rgb;
                    highp vec3 diff = abs(pixel - matte);
                    highp float alpha = smoothstep(0.012, 0.085, max(diff.r, max(diff.g, diff.b)));
                    highp vec3 rgb = clamp(pixel - matte * (1.0 - alpha), vec3(0.0), vec3(alpha));
                    gl_FragColor = qt_Opacity * vec4(rgb, alpha);
                }"
        }
    }
    TitleMark {
        x: 90; y: 70; width: 620; height: 220; maxW: 620; maxH: 220
        visible: !!face.scene && face.scene.style === 'carousel'
        scene: visible ? face.scene : null
    }
    Text {
        visible: face.wall
        x: 90; y: 100; text: Ui.text('Top Shows')
        font.family: Style.face(text); font.weight: Font.DemiBold; font.pixelSize: 44
        color: Qt.rgba(1, 1, 1, 0.62)
    }
    Item {
        id: strip
        NumberAnimation { id: scroll; target: strip; property: "x"; duration: 400; easing.type: Easing.OutCubic }
        Repeater {
            id: cards
            model: face.wall ? face.scene.items : []
            Card {
                x: homeView.marginX + index * (homeView.cardW + homeView.cardGap); y: 176
                item: modelData
                readyTexture: face.homeView.wallTexture(face.scene.slot, index, modelData.card)
                focused: homeView.mode === 'shelf' && index === face.followedCard
                pressed: focused && homeView.pressTarget === 'card'
                MouseArea {
                    anchors.fill: parent; hoverEnabled: homeView.pointerEnabled
                    onPositionChanged: { homeView.pointerLive = true; face.cardHovered(index); }
                    onClicked: face.cardClicked(index)
                }
            }
        }
    }
}
