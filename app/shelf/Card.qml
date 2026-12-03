import QtQuick 2.9
import "../ui"
// Poster, section heading and caption follow the same animated edges.
Item {
    id: card
    width: 840
    height: 472
    property var item: ({})
    property var readyTexture: null
    property bool focused: false
    property bool pressed: false
    z: focused ? 2 : 0

    PosterFocusMotion {
        id: motion
        focused: card.focused
        pressed: card.pressed
        posterHeight: card.height
    }
    readonly property real focusAmount: motion.amount
    readonly property real topOffset: motion.topOffset
    transform: Translate { y: motion.lift }
    scale: motion.zoom

    Shadow {
        shapeW: card.width
        shapeH: card.height
        radius: 34
        blur: 46
        dy: 26
        strength: 0.5
        opacity: card.focusAmount
        visible: opacity > 0
    }

    Rectangle { anchors.fill: parent; radius: 34; antialiasing: true; color: '#26262c'; visible: !card.readyTexture && art.status !== Image.Ready }

    RoundedImage {
        id: art
        anchors.fill: parent
        radius: 34
        alternateTexture: card.readyTexture
        source: card.readyTexture ? '' : card.item.card || ''
        poster: true
        lit: card.focusAmount
    }

    Text {
        transformOrigin: Item.Top
        scale: 1 / card.scale
        y: card.height + 19 / card.scale
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: card.item.name || ''
        font.family: Style.face(text)
        font.weight: Font.Medium
        font.pixelSize: 30
        color: 'white'
        TimedBlend { id: captionFade; active: card.focused; inMs: 105; outMs: 180 }
        opacity: captionFade.progress
        visible: opacity > 0
    }
}
