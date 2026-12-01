import QtQuick 2.9
import "."
import "FocusMotion.js" as FocusMotion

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

    property real focusAmount: 0
    onFocusedChanged: {
        motion.from = focusAmount;
        motion.started = Date.now();
        motion.restart();
    }
    Timer {
        id: motion
        interval: 1; repeat: true
        property real from: 0
        property double started: 0
        onTriggered: {
            var progress = FocusMotion.posterProgress(card.focused, Date.now() - started);
            card.focusAmount = from + ((card.focused ? 1 : 0) - from) * progress;
            if (progress === 1) stop();
        }
    }
    property real pressAmount: pressed ? 1 : 0
    Behavior on pressAmount { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }
    readonly property real liftY: -7 * focusAmount
    readonly property real topOffset: liftY - (scale - 1) * height / 2
    transform: Translate { y: card.liftY }
    scale: 1 + focusAmount * (0.063 - 0.025 * pressAmount)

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
