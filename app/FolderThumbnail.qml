import QtQuick 2.9
import "."
import "FolderLayout.js" as Layout

Grid {
    id: miniatures
    property var members: []
    property real iconScale: 1.67
    x: Layout.insetX; y: Layout.insetY
    columns: 3; columnSpacing: Layout.columnPitch - Layout.miniWidth; rowSpacing: Layout.rowPitch - Layout.miniHeight
    Repeater {
        model: miniatures.members.slice(0, 9)
        delegate: Rectangle {
            id: cell
            property var member: modelData
            width: Layout.miniWidth; height: Layout.miniHeight; radius: Layout.miniRadius; antialiasing: true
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
