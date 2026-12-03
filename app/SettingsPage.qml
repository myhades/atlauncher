import QtQuick 2.9
import QtQuick.Window 2.2
import "."

Item {
    id: panel
    anchors.fill: parent
    property var host
    property int slot
    property string pageId: ''
    property var page: ({title: '', rows: []})
    property int rowIndex: 0
    property bool departingFromPress: false
    readonly property bool current: slot === host.currentSlot
    readonly property bool focusVisible: !host.suspendFocus && (!current || (host.opened && !host.transitioning))
    readonly property bool interactive: current && focusVisible
    readonly property real position: current ? 1 - host.progress : -host.progress
    readonly property real offsetX: 200 * host.direction * position
    readonly property real listLeft: 1060
    readonly property real listWidth: 780
    // Contrast changes on its own clock. Keep the departing selection legible during the first half of the slide.
    readonly property real listOpacity: current ? Math.pow(host.titleMix, 0.61)
                                               : Math.pow(Math.max(0, 1 - host.titleMix / 0.50), 1.70)
    readonly property var selection: page.rows[rowIndex] || ({})
    readonly property int rowHeight: page.twoLineRows ? 120 : 66
    readonly property int rowGap: 14
    readonly property int listOrigin: 173
    readonly property real navigationHeight: panel.height - listOrigin - 37
    readonly property int topInset: 16
    readonly property real contentHeight: rowOffsets.length ? rowOffsets[rowOffsets.length - 1] + rowHeight : 0
    readonly property real maxScroll: Math.max(0, topInset + contentHeight + 18 - navigationHeight)
    property real scrollOffset: 0
    readonly property real scrollDestination: scroll.running ? scroll.to : scrollOffset
    visible: pageId !== ''
    // The dissolving selection stays above the incoming rows in either direction.
    z: current ? 0 : 1
    opacity: host.reveal

    function scrollFor(index, offset) {
        if (index < 0 || index >= rowOffsets.length) return 0;
        // At the lower stop, the second row below the focus is about 10% clipped. Mirror this at the top.
        var buffer = 2 * (rowHeight + rowGap) - 0.10 * rowHeight;
        var top = topInset + rowOffsets[index];
        var lowerStop = navigationHeight - rowHeight - buffer;
        var visibleOffset = Math.max(top - lowerStop, Math.min(offset, top - buffer));
        return Math.max(0, Math.min(maxScroll, visibleOffset));
    }
    function selectRow(index) {
        if (index === rowIndex) return;
        rowIndex = index;
        // A reversal uses the position currently on screen, even during a held-key scroll.
        var target = scrollFor(index, scrollOffset);
        if (scroll.running && scroll.to === target) return;
        scroll.stop();
        if (target !== scrollOffset) {
            scroll.to = target;
            scroll.start();
        }
    }
    NumberAnimation {
        id: scroll
        target: panel; property: "scrollOffset"
        duration: 250; easing.type: Easing.OutCubic
    }
    function populate(id, model, selected, savedOffset) {
        var samePage = pageId === id;
        var offset = samePage ? scrollDestination : (savedOffset || 0);
        page = model;
        rowIndex = selected;
        pageId = id;
        var target = scrollFor(selected, offset);
        if (!samePage || target !== scrollDestination) {
            scroll.stop();
            scrollOffset = target;
        }
    }
    function clear() {
        departingFromPress = false;
        populate('', {title: '', rows: []}, -1);
    }
    readonly property var rowOffsets: {
        var offsets = [], y = 0;
        for (var i = 0; i < page.rows.length; ++i) {
            // A section between rows occupies one 80 px row pitch. The first heading starts at the top of the list.
            if (page.rows[i].group) y += i === 0 ? 45 : 80;
            offsets.push(y);
            y += rowHeight + rowGap;
        }
        return offsets;
    }

    Text {
        readonly property bool chinese: /[\u3400-\u9fff]/.test(text)
        // Optically center a single Chinese sentence with its closing punctuation.
        readonly property real punctuationOffset: lineCount === 1 && /[。！？]$/.test(text) ? font.pixelSize / 4 : 0
        x: panel.host.illustration.x + (panel.host.illustration.width - width) / 2 + punctuationOffset
        y: panel.host.illustration.y + panel.host.illustration.height + (chinese ? 58 : 57)
        width: 840
        opacity: panel.listOpacity
        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
        text: panel.page.hideNotes ? '' : panel.selection.note || ''
        font.family: Style.face(text); font.weight: Font.Medium; font.pixelSize: chinese ? 29 : 30
        maximumLineCount: 8; elide: Text.ElideRight
        lineHeight: 36; lineHeightMode: Text.FixedHeight
        color: panel.host.noteColor
    }
    Text {
        readonly property bool chineseTitle: /[\u3400-\u9fff]/.test(text)
        anchors.horizontalCenter: panel.horizontalCenter
        horizontalAlignment: Text.AlignHCenter
        y: chineseTitle ? 59 : 56; width: panel.width - 160
        opacity: panel.current ? panel.host.titleMix : 1 - panel.host.titleMix
        elide: Text.ElideRight
        text: panel.page.title
        font.family: Style.face(text); font.weight: Font.Bold; font.pixelSize: chineseTitle ? 54 : 58
        color: panel.host.titleColor
    }
    Item {
        x: panel.listLeft + panel.offsetX
        width: panel.listWidth; height: parent.height
        opacity: panel.listOpacity
        Item {
            id: listWindow
            // The visual fade extends above the navigation area and down to the screen edge.
            readonly property int sideBleed: 52
            x: -sideBleed; y: panel.listOrigin - 20; width: parent.width + 2 * sideBleed; height: parent.height - y
            clip: true
            // These positions are relative to the resting list edge, in 1080p pixels.
            // On push the fade advances into the parent; on pop it recedes to the left.
            readonly property real fadeCenter: panel.host.direction > 0
                ? -60 + 130 * Math.pow(panel.host.progress, 0.45)
                : -60 - 65 * panel.host.progress
            readonly property bool fadeLeft: panel.host.transitioning && panel.offsetX < 0
            layer.enabled: panel.maxScroll > 0 || fadeLeft
            layer.smooth: true
            // Keep the unfiltered rows sharp when the desktop preview scales the 1080p scene up.
            readonly property real renderScale: Window.window && panel.width > 0 && panel.height > 0 ? Math.max(1, Screen.devicePixelRatio *
                Math.min(Window.window.width / panel.width, Window.window.height / panel.height)) : 1
            layer.textureSize: Qt.size(Math.ceil(width * renderScale), Math.ceil(height * renderScale))
            layer.effect: SettingsListEdges {
                viewport: Qt.size(listWindow.width, listWindow.height)
                hiddenAbove: panel.scrollOffset
                hiddenBelow: panel.maxScroll - panel.scrollOffset
                fadeLeft: listWindow.fadeLeft
                leftCenter: listWindow.fadeCenter - panel.offsetX - listWindow.x
            }
            Item {
                id: track
                width: parent.width
                y: panel.listOrigin - listWindow.y + panel.topInset - panel.scrollOffset
                Repeater {
                    model: panel.page.rows.length
                    delegate: Loader {
                        property int modelIndex: index
                        x: listWindow.sideBleed; y: panel.rowOffsets[index] || 0
                        width: panel.listWidth; height: panel.rowHeight
                        z: item && item.highlighted ? 2 : item && item.focusFill > 0 ? 1 : 0
                        // Keep one extra row on each side for the focus and scroll animations.
                        active: y + track.y < listWindow.height + height + 58 && y + track.y > -2 * height - 58
                        sourceComponent: settingsRow
                    }
                }
                Component {
                    id: settingsRow
                    Item {
                        id: row
                        readonly property int itemIndex: parent ? parent.modelIndex : -1
                        readonly property var info: panel.page.rows[itemIndex] || ({})
                        readonly property bool highlighted: itemIndex === panel.rowIndex && panel.focusVisible
                        readonly property color accessoryInk: highlighted ? panel.host.focusedSecondary : panel.host.secondaryColor
                        readonly property bool pressed: highlighted && !info.readOnly && (panel.current ?
                            pointer.pressed || panel.host.heldIndex === itemIndex : panel.departingFromPress)
                        property real focusFill: highlighted ? 1 : 0
                        Behavior on focusFill { NumberAnimation { duration: row.highlighted ? 82 : 65; easing.type: Easing.OutQuad } }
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
                            x: 32; y: -48; text: row.info.group || ''
                            font.family: Style.face(text); font.weight: Font.Bold; font.pixelSize: 28
                            font.capitalization: Ui.language === 'en' || Ui.language === 'de' ? Font.AllUppercase : Font.MixedCase
                            color: panel.host.groupColor
                        }
                        Shadow {
                            opacity: row.focusFill; visible: opacity > 0
                            shapeW: row.width + 2 * row.outset; shapeH: row.height + 2 * row.outset
                            radius: shapeH / 2; blur: 62; dy: 22.5; strength: 0.31
                            x: -row.outset - blur; y: -row.outset - blur + dy
                        }
                        Rectangle {
                            x: -row.outset; y: -row.outset
                            width: row.width + 2 * row.outset; height: row.height + 2 * row.outset
                            radius: Math.min(33 + row.outset, height / 2); antialiasing: true
                            property real whiteLevel: row.pressed ? 252 / 255 : 1
                            Behavior on whiteLevel { NumberAnimation { duration: 82; easing.type: Easing.OutQuad } }
                            color: Qt.tint(panel.host.rowColor, Qt.rgba(whiteLevel, whiteLevel, whiteLevel, row.focusFill))
                        }
                        Row {
                            x: 31 - row.outset * 0.75; width: row.width - 2 * x; height: row.height
                            Column {
                                width: parent.width - valueText.width - arrow.width - check.width - spinner.width
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    width: parent.width; text: row.info.label || ''; elide: Text.ElideRight
                                    font.family: Style.face(text); font.weight: panel.page.twoLineRows ? Font.DemiBold : Font.Medium; font.pixelSize: 38
                                    color: row.highlighted ? 'black' : panel.host.labelColor
                                    opacity: row.info.busy ? 0.2 : 1
                                }
                                Text {
                                    width: parent.width; text: row.info.detail || ''; visible: !!text; elide: Text.ElideRight
                                    font.family: Style.face(text); font.pixelSize: 30; font.weight: Font.Medium
                                    color: row.accessoryInk
                                }
                            }
                            Text {
                                id: valueText
                                anchors.verticalCenter: parent.verticalCenter; leftPadding: 24; rightPadding: arrow.visible ? 30 : 0
                                text: typeof row.info.value === 'function' ? row.info.value() : row.info.value || ''
                                visible: !!text
                                width: text ? Math.min(Math.ceil(valueMetrics.advanceWidth) + leftPadding + rightPadding, parent.width * 0.54) : 0
                                horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
                                font.family: Style.face(text); font.weight: Font.Normal; font.pixelSize: 38; font.letterSpacing: 0.5
                                color: row.accessoryInk
                                TextMetrics { id: valueMetrics; font: valueText.font; text: valueText.text }
                            }
                            Canvas {
                                id: arrow
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !!(row.info.page || row.info.choices || row.info.input); width: visible ? 24 : 0; height: 34
                                property color ink: row.accessoryInk
                                onInkChanged: requestPaint()
                                onPaint: {
                                    var ctx = getContext('2d'); ctx.clearRect(0, 0, width, height);
                                    ctx.strokeStyle = ink; ctx.lineWidth = 4; ctx.lineJoin = ctx.lineCap = 'round';
                                    ctx.beginPath(); ctx.moveTo(3, 2.5); ctx.lineTo(17, 17); ctx.lineTo(3, 31.5); ctx.stroke();
                                }
                            }
                            Text {
                                id: check
                                anchors.verticalCenter: parent.verticalCenter
                                visible: row.info.checked === true; width: visible ? 39 : 0
                                horizontalAlignment: Text.AlignRight
                                text: Style.symbol('checkmark') || '\u2713'
                                font.family: Style.font; font.pixelSize: 35; font.weight: Font.DemiBold
                                color: row.accessoryInk
                            }
                            Loader {
                                id: spinner
                                anchors.verticalCenter: parent.verticalCenter
                                active: !!row.info.busy; visible: active
                                width: active ? 36 : 0; height: 36
                                sourceComponent: Item {
                                    id: wheel
                                    property int phase: 0
                                    Timer { interval: 100; running: wheel.visible; repeat: true; onTriggered: wheel.phase = (wheel.phase + 1) % 8 }
                                    Repeater {
                                        model: 8
                                        Item {
                                            anchors.fill: parent
                                            rotation: index * 45
                                            Rectangle {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: 5; height: 12; radius: 2.5; antialiasing: true
                                                color: row.highlighted || panel.host.light ? 'black' : 'white'
                                                opacity: Math.max(.19, .60 - .10 * ((wheel.phase - index + 8) % 8))
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        MouseArea {
                            id: pointer
                            anchors.fill: parent; enabled: panel.interactive
                            hoverEnabled: panel.host.pointerEnabled
                            onPositionChanged: {
                                var p = mapToItem(null, mouse.x, mouse.y);
                                var last = panel.host.lastPointer;
                                if (Math.abs(p.x - last.x) < 0.5 && Math.abs(p.y - last.y) < 0.5) return;
                                panel.host.lastPointer = p;
                                panel.host.hovered(row.itemIndex);
                            }
                            onPressed: panel.host.hovered(row.itemIndex)
                            onClicked: if (!row.info.readOnly) panel.host.clicked(row.itemIndex)
                        }
                    }
                }
            }
        }
    }
}
