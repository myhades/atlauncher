import QtQuick 2.9
import "."

Item {
    id: panel
    anchors.fill: parent
    property var host
    property int slot
    property string pageId: ''
    property var page: ({title: '', rows: []})
    property int rowIndex: 0
    property bool populating: false
    property bool departingFromPress: false
    readonly property bool arrival: slot === host.arrivalSlot
    readonly property bool current: slot === host.currentSlot
    readonly property bool interactive: current && host.opened && !host.transitioning
    readonly property real position: arrival ? 1 - host.progress : -host.progress
    readonly property var selection: page.rows[rowIndex] || ({})
    visible: pageId !== ''
    z: arrival ? 1 : 0
    opacity: host.reveal * (arrival ? Math.pow(host.progress, 0.75) : Math.pow(1 - host.progress, 3))

    function populate(id, model, selected) {
        populating = true;
        page = model;
        rowIndex = selected;
        pageId = id;
        populating = false;
    }
    function clear() {
        departingFromPress = false;
        populate('', {title: '', rows: []}, -1);
    }
    readonly property var rowOffsets: {
        var offsets = [], y = 0;
        for (var i = 0; i < page.rows.length; ++i) {
            if (page.rows[i].group) y += 58;
            offsets.push(y);
            y += 80;
        }
        return offsets;
    }

    Text {
        x: 200; y: 726; width: 460
        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
        text: panel.selection.note || ''
        font.family: Style.face(text); font.weight: Font.Medium; font.pixelSize: 24
        maximumLineCount: 9; elide: Text.ElideRight
        lineHeight: 33; lineHeightMode: Text.FixedHeight
        color: '#a9aeb6'
    }
    Item {
        x: 860 + 200 * panel.host.direction * panel.position
        width: 920; height: parent.height
        Text {
            x: 0; y: 54; width: parent.width
            elide: Text.ElideRight
            text: panel.page.title
            font.family: Style.face(text); font.weight: Font.Bold; font.pixelSize: 57
            color: '#59595b'
        }
        Item {
            x: -14; y: 168; width: parent.width + 28; height: 870
            clip: true
            Item {
                id: track
                width: parent.width
                readonly property real last: panel.rowOffsets[panel.rowOffsets.length - 1] || 0
                y: 16 - Math.max(0, Math.min((panel.rowOffsets[panel.rowIndex] || 0) - 580, last + 100 - parent.height))
                Behavior on y {
                    enabled: panel.interactive && !panel.populating
                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                }
                Repeater {
                    model: panel.page.rows.length
                    delegate: Item {
                        id: row
                        x: 14; y: panel.rowOffsets[index] || 0
                        width: track.width - 28; height: 66
                        readonly property var info: panel.page.rows[index] || ({})
                        readonly property bool highlighted: index === panel.rowIndex && (!panel.current || panel.interactive)
                        readonly property bool pressed: highlighted && (panel.current ?
                            pointer.pressed || panel.host.heldIndex === index : panel.departingFromPress)
                        property real outset: highlighted ? (pressed ? 1 : 4) : 0
                        Behavior on outset {
                            NumberAnimation {
                                duration: row.pressed ? 82 : row.highlighted ? 105 : 125
                                easing.type: Easing.Bezier
                                easing.bezierCurve: [0.20, 0.0, 0.24, 1.0, 1.0, 1.0]
                            }
                        }
                        Text {
                            visible: !!row.info.group
                            x: 32; y: -44; text: row.info.group || ''
                            font.family: Style.face(text); font.weight: Font.DemiBold; font.pixelSize: 27
                            color: '#92969c'
                        }
                        Rectangle {
                            x: -row.outset; y: -row.outset
                            width: row.width + 2 * row.outset; height: row.height + 2 * row.outset
                            radius: height / 2; antialiasing: true
                            color: row.highlighted ? (row.pressed ? '#fcfcfc' : '#ffffff') : '#33363b'
                            Behavior on color { ColorAnimation { duration: row.highlighted ? 82 : 65; easing.type: Easing.OutQuad } }
                        }
                        Row {
                            x: 31 - row.outset * 0.75; width: row.width - 2 * x; height: row.height
                            Text {
                                width: parent.width - valueText.width - arrow.width
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.info.label || ''; elide: Text.ElideRight
                                font.family: Style.face(text); font.weight: Font.Medium; font.pixelSize: 38
                                color: row.highlighted ? '#08090b' : '#f7f8fa'
                            }
                            Text {
                                id: valueText
                                anchors.verticalCenter: parent.verticalCenter; leftPadding: 24; rightPadding: arrow.visible ? 12 : 0
                                text: row.info.value || ''; visible: !!text
                                width: text ? Math.min(Math.ceil(valueMetrics.advanceWidth) + leftPadding + rightPadding, parent.width * 0.54) : 0
                                elide: Text.ElideRight
                                font.family: Style.face(text); font.weight: Font.Medium; font.pixelSize: 38
                                color: row.highlighted ? '#66686b' : '#bbc0c7'
                                TextMetrics { id: valueMetrics; font: valueText.font; text: valueText.text }
                            }
                            Canvas {
                                id: arrow
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !!row.info.page; width: visible ? 21 : 0; height: 34
                                property color ink: row.highlighted ? '#999999' : '#727477'
                                onInkChanged: requestPaint()
                                onPaint: {
                                    var ctx = getContext('2d'); ctx.clearRect(0, 0, width, height);
                                    ctx.strokeStyle = ink; ctx.lineWidth = 4; ctx.lineJoin = ctx.lineCap = 'round';
                                    ctx.beginPath(); ctx.moveTo(3, 2.5); ctx.lineTo(17, 17); ctx.lineTo(3, 31.5); ctx.stroke();
                                }
                            }
                        }
                        MouseArea {
                            id: pointer
                            anchors.fill: parent; enabled: panel.interactive
                            hoverEnabled: panel.host.pointerEnabled
                            property point last: Qt.point(-1, -1)
                            onPositionChanged: {
                                var p = mapToItem(null, mouse.x, mouse.y);
                                if (p.x !== last.x || p.y !== last.y) { last = p; panel.host.hovered(index); }
                            }
                            onPressed: panel.host.hovered(index)
                            onClicked: panel.host.clicked(index)
                        }
                    }
                }
            }
        }
    }
}
