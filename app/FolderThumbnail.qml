import QtQuick 2.9
import "."

Grid {
    id: miniatures
    property var members: []
    property real iconScale: 1.67
    columns: 3; columnSpacing: 26; rowSpacing: 12
    Repeater {
        model: miniatures.members.slice(0, 9)
        delegate: Rectangle {
            id: cell
            property var member: modelData
            width: 56; height: 34; radius: 6; antialiasing: true
            color: member.color || '#3a414d'
            Loader {
                anchors.fill: parent
                sourceComponent: cell.member.glyph && Style.symbol(cell.member.glyph) ? symbolArt :
                                 cell.member.tile ? tileArt : cell.member.icon ? iconArt : initials
                Component {
                    id: symbolArt
                    Rectangle {
                        radius: cell.radius; color: '#676d76'
                        Glyph { anchors.centerIn: parent; width: 21; height: 21; name: cell.member.glyph; color: 'white' }
                    }
                }
                Component { id: tileArt; RoundedImage { source: cell.member.tile; radius: cell.radius } }
                Component {
                    id: iconArt
                    IconTile { source: cell.member.icon; radius: cell.radius; color: cell.color; iconScale: miniatures.iconScale }
                }
                Component {
                    id: initials
                    Text {
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        text: Ui.appName(cell.member).slice(0, 1); font.family: Style.face(text); font.pixelSize: 16; color: 'white'
                    }
                }
            }
        }
    }
}
