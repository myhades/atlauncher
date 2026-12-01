import QtQuick 2.9
import "."
import "ShelfMotion.js" as Motion

Item {
    id: face
    property var homeView
    property var scene: null
    property var pictureLayer: null
    property bool active: false
    readonly property bool wall: !!scene && scene.style === 'row'
    readonly property bool heading: !!scene && scene.style === 'carousel' && homeView.mode === 'home'
    width: 1920; height: 760
    x: pictureLayer ? pictureLayer.offset : 0
    z: active ? 1 : 0
    opacity: active && !homeView.grid && (wall || heading || (scene && scene.mark)) ? 1 : 0
    visible: opacity > 0
    enabled: active
    Behavior on opacity { NumberAnimation { duration: Motion.fadeMs; easing.type: Easing.Bezier; easing.bezierCurve: Motion.fadeCurve } }
    signal cardHovered(int cardIndex)
    signal cardClicked(int cardIndex)

    function enter(next, layer) { scene = next; pictureLayer = layer; active = true; }
    function cardAt(index) { return cards.itemAt(index); }

    Image {
        anchors.horizontalCenter: parent.horizontalCenter; y: 175
        width: 780; height: 400; fillMode: Image.PreserveAspectFit
        source: face.scene && face.scene.mark || ''
        asynchronous: true; smooth: true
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
        x: -Math.max(0, Math.min(homeView.card, cards.count - 1) - 1) * (homeView.cardW + homeView.cardGap)
        Behavior on x { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        Repeater {
            id: cards
            model: face.wall ? face.scene.items : []
            Card {
                x: homeView.marginX + index * (homeView.cardW + homeView.cardGap); y: 176
                item: modelData
                readyTexture: face.homeView.wallTexture(face.scene.slot, index, modelData.card)
                focused: face.active && homeView.mode === 'shelf' && index === homeView.card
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
