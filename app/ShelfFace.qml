import QtQuick 2.9
import QtGraphicalEffects 1.0
import "."
import "ShelfMotion.js" as Motion

PosterViewport {
    id: face
    property var homeView
    property var scene: null
    property bool active: false
    readonly property bool wall: !!scene && scene.style === 'row'
    readonly property bool heading: !!scene && scene.style === 'carousel' && homeView.mode !== 'shelf'
    y: wall ? homeView.dockShift : 0
    height: 760
    z: active ? 1 : 0
    readonly property bool hasContent: wall || heading || !!(scene && scene.mark)
    property real faceOpacity: active && hasContent ? 1 : 0
    opacity: paging && hasContent ? 1 : faceOpacity
    visible: opacity > 0 && !!pictureLayer && pictureLayer.visible
    enabled: active
    Behavior on faceOpacity { NumberAnimation { duration: Motion.fadeMs; easing.type: Easing.Bezier; easing.bezierCurve: Motion.fadeCurve } }
    function cardAt(area, x, y) {
        for (var i = 0; i < cards.count; ++i) {
            var card = cards.itemAt(i);
            if (!card) continue;
            var point = card.mapFromItem(area, x, y);
            if (card.contains(point)) return i;
        }
        return -1;
    }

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

    // Blur the title/mark with its underlying image; the wall moves as a separate strip.
    readonly property real brandFrost: !wall && hasContent ? homeView.gridProgress : 0
    Item {
        width: 1920; height: face.height
        opacity: 1 - face.brandFrost
        Item {
            id: branding
            anchors.fill: parent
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
                    // Separate the matte first so softening the metal does not erode the tooth edges.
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
                            highp vec3 metal = rgb / max(alpha, 0.001);
                            highp float luminance = dot(metal, vec3(0.2126, 0.7152, 0.0722));
                            highp float gain = 0.85 * luminance + 0.10 * smoothstep(0.96, 1.0, luminance);
                            gl_FragColor = qt_Opacity * vec4(rgb * gain, alpha);
                        }"
                }
            }
            TitleMark {
                x: 90; y: 70; width: 620; height: 220; maxW: 620; maxH: 220
                visible: !!face.scene && face.scene.style === 'carousel'
                scene: visible ? face.scene : null
            }
        }
    }
    ShaderEffectSource {
        id: smallBrand
        sourceItem: face.visible && face.brandFrost > 0 ? branding : null
        textureSize: Qt.size(240, 95)
        smooth: true; visible: false
    }
    FastBlur {
        width: 240; height: 95
        transformOrigin: Item.TopLeft; scale: 8
        source: smallBrand
        radius: 32
        visible: face.brandFrost > 0 && face.visible
        opacity: face.brandFrost * (1 - 0.48 * face.brandFrost)
    }
    Text {
        visible: face.wall
        x: 90; y: 100 + strip.topOffset; text: Ui.text('Top Shows')
        font.family: Style.face(text); font.weight: Font.DemiBold; font.pixelSize: 44
        color: Qt.rgba(1, 1, 1, 0.62)
    }
    Item {
        id: strip
        // The section heading sits over its leading card. Interpolate that edge while the strip scrolls.
        readonly property real topOffset: {
            if (!cards.count) return 0;
            var position = Math.min(cards.count - 1, Math.max(0, -x / (homeView.cardW + homeView.cardGap)));
            var index = Math.floor(position), fraction = position - index;
            var first = cards.itemAt(index), next = cards.itemAt(index + 1);
            return first ? first.topOffset + (next ? (next.topOffset - first.topOffset) * fraction : 0) : 0;
        }
        NumberAnimation { id: scroll; target: strip; property: "x"; duration: 400; easing.type: Easing.OutCubic }
        Repeater {
            id: cards
            model: face.wall ? face.scene.items.length : 0
            Card {
                x: homeView.marginX + index * (homeView.cardW + homeView.cardGap); y: 176
                item: face.scene.items[index]
                readyTexture: face.homeView.wallTexture(face.scene.slot, index, item.card)
                focused: homeView.mode === 'shelf' && index === face.followedCard
                pressed: focused && homeView.pressTarget === 'card'
            }
        }
    }
}
