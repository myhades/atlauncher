import QtQuick 2.9
import "."

PosterViewport {
    id: page
    property var homeView
    height: 1080
    // Extra travel from the artwork's position to the leading edge of the detail panel.
    readonly property real detailShift: !paging ? 0 :
        (pictureLayer.onRight ? pictureLayer.clipLeft : pictureLayer.clipRight - pictureLayer.width) - pictureLayer.offset
    readonly property var scene: pictureLayer ? pictureLayer.scene : null
    readonly property var film: scene && scene.item
    readonly property bool present: !!film && homeView.carouselFull && scene.style === 'carousel' &&
                                    scene.appId === (homeView.apps[homeView.shelfApp] || {}).id &&
                                    (pictureLayer.entering || paging)
    property real presence: present ? 1 : 0
    Behavior on presence { NumberAnimation { duration: 210 } }
    opacity: paging && present ? 1 : presence
    enabled: present && pictureLayer.entering

    TitleMark {
        x: 90 + page.detailShift * summary.opacity
        y: 500; width: 680; height: 220
        maxW: width; maxH: height; scene: page.scene
    }
    Item {
        id: summary
        x: 90 + page.detailShift; y: 810; width: 1740; height: 180
        opacity: page.homeView.filmDetails ? 1 : 0
        visible: opacity > 0
        enabled: page.homeView.filmDetails
        Behavior on opacity { NumberAnimation { duration: 230; easing.type: Easing.OutQuad } }
        transform: Translate { y: 14 * (1 - summary.opacity) }
        Column {
            spacing: 15
            Repeater {
                model: [Ui.text('Play'), Ui.text('More Info')]
                Pill {
                    width: 370; height: 80
                    label: modelData; playIcon: index === 0
                    focused: page.homeView.pill === index
                    pressed: focused && page.homeView.pressTarget === (index === 0 ? 'play' : 'info')
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: page.homeView.pointerEnabled
                        onPositionChanged: page.homeView.pill = index
                        onClicked: { page.homeView.pill = index; page.homeView.press(); }
                    }
                }
            }
        }
        Column {
            x: 420; width: summary.width - x; spacing: 16
            Text {
                width: parent.width; visible: !!text
                text: page.film && page.film.overview || ''
                textFormat: Text.PlainText; wrapMode: Text.WordWrap
                maximumLineCount: 4; elide: Text.ElideRight
                font.family: Style.face(text); font.weight: Font.Medium; font.pixelSize: 30
                color: 'white'
            }
            Row {
                spacing: 14
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        var f = page.film;
                        if (!f) return '';
                        var fields = [f.genre, f.year];
                        if (f.runtime > 0) fields.push(Ui.text('%1 min', f.runtime));
                        else if (f.episodeMinutes > 0) fields.push(Ui.text('%1 min per episode', f.episodeMinutes));
                        return fields.filter(function(v) { return !!v; }).join('   ·   ');
                    }
                    color: '#99ffffff'; font.family: Style.face(text); font.weight: Font.Medium; font.pixelSize: 28
                }
                Repeater {
                    model: page.film && page.film.formats || []
                    Item {
                        id: formatMark
                        readonly property string label: String(modelData)
                        readonly property bool resolution: /^(4K|8K|HD|SD|UHD)$/i.test(label)
                        readonly property bool twoLines: /^Dolby\s+/i.test(label)
                        anchors.verticalCenter: parent.verticalCenter
                        width: badge.implicitWidth + (twoLines ? 2 : 12); height: 22
                        opacity: 0.51
                        Rectangle {
                            anchors.fill: parent; visible: !formatMark.twoLines; radius: 4
                            color: formatMark.resolution ? 'white' : 'transparent'
                            border.width: 2; border.color: 'white'
                        }
                        Text {
                            id: badge; anchors.centerIn: parent
                            text: formatMark.twoLines ? formatMark.label.replace(/\s+/, '\n') : formatMark.label
                            horizontalAlignment: Text.AlignHCenter
                            color: formatMark.resolution ? '#171717' : 'white'
                            font.family: Style.face(text); font.weight: Font.Bold
                            font.pixelSize: formatMark.twoLines ? 13 : 17
                            lineHeightMode: Text.FixedHeight; lineHeight: formatMark.twoLines ? 12 : 20
                        }
                    }
                }
            }
        }
    }
}
