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
    readonly property bool heading: !!scene && scene.style === 'carousel'
    y: wall ? homeView.dockShift : 0
    height: heading ? 1080 : 760
    property bool groupWithPicture: false
    z: groupWithPicture ? 2 : active ? 1 : 0
    readonly property bool hasContent: wall || heading || !!(scene && scene.mark)
    property real faceOpacity: active && hasContent ? 1 : 0
    opacity: (paging || groupWithPicture) && hasContent ? 1 : faceOpacity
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

    property int firstVisibleCard: 0
    readonly property int wallCount: wall ? scene.items.length : 0
    // Two whole posters fit. Keep their positions until focus crosses either edge.
    function windowStart(first, index, count) {
        var lastStart = Math.max(0, count - 2);
        return Math.min(lastStart, index, Math.max(first, index - 1));
    }
    function stripPosition(first) { return -first * (homeView.cardW + homeView.cardGap); }
    function followCard() {
        if (followedCard < 0 || !wallCount) { scroll.stop(); return; }
        firstVisibleCard = windowStart(firstVisibleCard, followedCard, wallCount);
        var target = stripPosition(firstVisibleCard);
        if (scroll.running && scroll.to === target) return;
        scroll.stop();
        if (strip.x !== target) {
            scroll.to = target;
            scroll.start();
        }
    }
    onFollowedCardChanged: followCard()
    onWallCountChanged: followCard()
    function enter(next, layer) {
        scroll.stop();
        firstVisibleCard = next.style === 'row' && next.items.length ?
            windowStart(0, homeView.card, next.items.length) : 0;
        strip.x = stripPosition(firstVisibleCard);
        scene = next;
        pictureLayer = layer;
        active = true;
    }

    // Blur the title/mark with its underlying image; the wall moves as a separate strip.
    readonly property real brandFrost: !wall && hasContent ? homeView.gridFrost : 0
    Item {
        id: branding
        width: 1920; height: face.height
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
            // Keep the same title on the artwork as the Dock moves out and the pager appears.
            readonly property bool needsClearance: !!scene && scene.pageIndex > 0 && y + height - inkHeight < 590
            x: 90 + (needsClearance ? 105 : 0)
            y: 500; width: 680; height: 220
            maxW: width; maxH: height
            visible: face.heading
            scene: visible ? face.scene : null
        }
    }
    // Capture the mark before applying opacity. One composite controls its sharp and diffuse contributions.
    readonly property bool hasBrand: !!scene && (!!scene.mark || scene.style === 'carousel')
    ShaderEffectSource {
        id: sharpBrand
        sourceItem: face.hasBrand ? branding : null
        hideSource: true; visible: false; smooth: true
    }
    ShaderEffectSource {
        id: smallBrand
        sourceItem: face.hasBrand ? branding : null
        width: 160; height: 64
        textureSize: Qt.size(160, 64)
        hideSource: true; visible: false; smooth: true
    }
    FastBlur {
        id: diffuseBrand
        width: smallBrand.width; height: smallBrand.height
        source: smallBrand; radius: 63
        visible: false
    }
    ShaderEffectSource {
        id: diffuseTexture
        sourceItem: face.hasBrand ? diffuseBrand : null
        visible: false; smooth: true
    }
    ShaderEffect {
        width: branding.width; height: branding.height
        visible: face.hasBrand
        property variant sharp: sharpBrand
        property variant diffuse: diffuseTexture
        property real frost: face.brandFrost
        fragmentShader: "
            varying highp vec2 qt_TexCoord0;
            uniform sampler2D sharp;
            uniform sampler2D diffuse;
            uniform lowp float frost;
            uniform lowp float qt_Opacity;
            void main() {
                lowp float clear = (1.0 - frost) * (1.0 - frost);
                lowp vec4 col = mix(texture2D(diffuse, qt_TexCoord0), texture2D(sharp, qt_TexCoord0), clear);
                col.rgb *= 1.0 - 0.48 * frost;
                gl_FragColor = col * qt_Opacity;
            }"
    }
    // Track the left slot so a page turn on the same side can keep the heading at rest.
    PosterFocusMotion {
        id: headingMotion
        readonly property Item leftPoster: face.wall && face.firstVisibleCard < cards.count ? cards.itemAt(face.firstVisibleCard) : null
        posterHeight: leftPoster ? leftPoster.height : 0
        focused: face.followedCard >= 0 && homeView.mode === 'shelf' && face.followedCard <= face.firstVisibleCard
        pressed: focused && homeView.pressTarget === 'card'
    }
    Text {
        objectName: "wallHeading"
        visible: face.wall
        x: homeView.marginX; y: 107 + headingMotion.topOffset; text: Ui.text('Top Shows')
        font.family: Style.face(text); font.weight: Font.DemiBold; font.pixelSize: 44
        color: Qt.rgba(1, 1, 1, 0.35)
    }
    Item {
        id: strip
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
