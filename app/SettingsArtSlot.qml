import QtQuick 2.9
import "."

Item {
    id: slot
    property var app: null
    readonly property string tile: app && app.tile || ''
    readonly property string icon: app && app.icon || ''
    readonly property bool useTile: !!tile && banner.status !== Image.Error
    readonly property bool useIcon: !useTile && !!icon && nativeIcon.status !== Image.Error
    readonly property bool ready: !!app && (useTile ? banner.status === Image.Ready :
                                            useIcon ? nativeIcon.status === Image.Ready : true)

    RoundedImage {
        id: banner
        anchors.fill: parent
        visible: slot.useTile
        source: slot.tile
        radius: 42
    }
    IconTile {
        id: nativeIcon
        anchors.fill: parent
        visible: slot.useIcon
        source: slot.useTile ? '' : slot.icon
        color: slot.app && slot.app.color || '#45464c'
        radius: 42
    }
    Rectangle {
        anchors.fill: parent
        visible: !!slot.app && !slot.useTile && !slot.useIcon
        color: nativeIcon.color
        radius: 42
        Text {
            anchors.centerIn: parent
            width: parent.width - 32
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: slot.app ? Ui.appName(slot.app) : ''
            font.family: Style.face(text); font.pixelSize: 30; font.weight: Font.Medium
            color: 'white'
        }
    }
}
