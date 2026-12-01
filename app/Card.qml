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

    function kick(dx) { kickAnim.dir = dx < 0 ? -1 : 1; kickAnim.restart(); }
    function land() { }

    property real focusAmount: focused ? 1 : 0
    Behavior on focusAmount {
        NumberAnimation {
            duration: card.focused ? FocusMotion.enterMs : FocusMotion.leaveMs
            easing.type: Easing.Bezier
            easing.bezierCurve: card.focused ? FocusMotion.enterCurve : FocusMotion.leaveCurve
        }
    }
    property real pressAmount: pressed ? 1 : 0
    Behavior on pressAmount { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }
    readonly property real liftY: -4 * focusAmount
    readonly property real topOffset: liftY - (scale - 1) * height / 2
    transform: Translate { y: card.liftY }
    scale: 1 + focusAmount * (0.06 - 0.025 * pressAmount)

    Shadow {
        shapeW: card.width
        shapeH: card.height
        radius: 34
        blur: 46
        dy: 26
        strength: 0.5
        opacity: card.focused ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 250 } }
    }

    Rectangle { anchors.fill: parent; radius: 34; antialiasing: true; color: '#26262c'; visible: !card.readyTexture && art.status !== Image.Ready }

    Item {
        anchors.fill: parent
        transform: Rotation {
            id: tilt
            origin.x: 420
            origin.y: 236
            axis: Qt.vector3d(0, 1, 0)
            angle: 0
        }
        SequentialAnimation {
            id: kickAnim
            property real dir: 1
            NumberAnimation { target: tilt; property: 'angle'; to: 5 * kickAnim.dir; duration: 88; easing.type: Easing.OutQuad }
            NumberAnimation { target: tilt; property: 'angle'; to: -1.2 * kickAnim.dir; duration: 198; easing.type: Easing.InOutQuad }
            NumberAnimation { target: tilt; property: 'angle'; to: 0; duration: 234; easing.type: Easing.InOutQuad }
        }
        RoundedImage {
            id: art
            anchors.fill: parent
            radius: 34
            alternateTexture: card.readyTexture
            source: card.readyTexture ? '' : card.item.card || ''
            lit: card.focused ? 1 : 0
            Behavior on lit { NumberAnimation { duration: 250 } }
        }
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
        opacity: Math.max(0, Math.min(1, card.focusAmount))
        visible: opacity > 0
    }
}
