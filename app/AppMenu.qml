import QtQuick 2.9
import "."
import "MenuBlur.js" as MenuBlur

/* The app menu (hold OK on an app), as on tvOS 26: a frosted glass panel beside the icon, one row per action with
   its SF Symbol; the focused row is a white pill. Delete is system red. Home places it (x, y) and handles the keys; this only draws. */
Item {
    id: menu
    property var rows: []          // [{ id, label, glyph, red }]
    property int index: 0
    property bool inactive: false
    property bool shown: false
    property Item sceneSource
    property point pivot
    property bool primary: false
    property real zoom: 0.52
    property real reveal: 0
    property real exposed: 1
    readonly property real surfaceHeight: height * exposed
    onShownChanged: {
        panelMotion.stop();
        var openingPrimary = primary && shown;
        if (openingPrimary && reveal < 0.001) {
            zoom = 0.15;
            exposed = 0.54;
        }
        // Set each leg before starting: a Behavior bound to shown can use the previous leg's timing.
        zoomMotion.duration = openingPrimary ? 315 : 245;
        zoomMotion.easing.type = openingPrimary ? Easing.Bezier : Easing.InOutSine;
        zoomMotion.to = shown ? 1 : 0.52;
        fadeMotion.duration = openingPrimary ? 145 : 245;
        fadeMotion.to = shown ? 1 : 0;
        heightMotion.duration = openingPrimary ? 210 : 245;
        heightMotion.easing.type = openingPrimary ? Easing.OutQuad : Easing.InOutSine;
        heightMotion.to = shown || !primary ? 1 : 0.54;
        panelMotion.start();
    }
    ParallelAnimation {
        id: panelMotion
        NumberAnimation {
            id: zoomMotion; target: menu; property: "zoom"
            easing.bezierCurve: [0.36, 0.76, 0.34, 1.10, 1, 1]
        }
        NumberAnimation { id: fadeMotion; target: menu; property: "reveal"; easing.type: Easing.InOutSine }
        NumberAnimation { id: heightMotion; target: menu; property: "exposed" }
    }
    function place(left, top, startX, startY) {
        x = left; y = top; pivot = Qt.point(startX - left, startY - top);
        shown = true;
    }

    // Concentric corners: the panel's radius is the focus pill's (rowH / 2) plus the gap around it (pad), so the pill
    // sits in the panel with an even margin, as on tvOS.
    readonly property int rowH: 66
    readonly property int verticalPad: 19
    readonly property int pad: 16
    readonly property real radius: rowH / 2 + pad
    width: primary ? 460 : 438
    height: verticalPad * 2 + Math.min(rows.length, 10) * rowH

    signal activated(int row)
    signal hovered(int row)

    opacity: reveal
    transform: Scale { origin.x: menu.pivot.x; origin.y: menu.pivot.y; xScale: menu.zoom; yScale: menu.zoom }
    enabled: shown
    visible: opacity > 0

    Shadow { shapeW: menu.width; shapeH: menu.surfaceHeight; radius: menu.radius; blur: 50; dy: 24; strength: 0.4 }
    // Capture only the covered area. The submenu's source includes the parent menu.
    ShaderEffectSource {
        id: underlay
        readonly property int bleed: 36
        sourceItem: menu.visible ? menu.sceneSource : null
        readonly property real cropX: Math.min(0, menu.pivot.x) - bleed
        readonly property real cropY: Math.min(0, menu.pivot.y) - bleed
        sourceRect: Qt.rect(menu.x + cropX, menu.y + cropY,
                            Math.max(menu.width, menu.pivot.x) + bleed - cropX,
                            Math.max(menu.height, menu.pivot.y) + bleed - cropY)
        textureSize: Qt.size(Math.ceil(sourceRect.width), Math.ceil(sourceRect.height))
        visible: false; live: true; smooth: true
    }
    // Decimate only the horizontally filtered axis; keep every row for the vertical pass.
    ShaderEffect {
        id: horizontal
        width: underlay.sourceRect.width; height: underlay.sourceRect.height
        visible: false
        property variant source: underlay
        property real texel: 1 / Math.max(1, underlay.textureSize.width)
        fragmentShader: "
            varying highp vec2 qt_TexCoord0;
            uniform sampler2D source;
            uniform highp float texel;
            uniform lowp float qt_Opacity;
            " + MenuBlur.shader + "
            void main() { gl_FragColor = vec4(blurMenu(qt_TexCoord0, vec2(texel, 0.0)), 1.0) * qt_Opacity; }"
    }
    ShaderEffectSource {
        id: filtered
        sourceItem: menu.visible ? horizontal : null
        textureSize: Qt.size(Math.ceil(horizontal.width / 2), Math.ceil(horizontal.height))
        visible: false; smooth: true; live: true
    }
    ShaderEffect {
        width: menu.width; height: menu.surfaceHeight
        property variant source: filtered
        property size panel: Qt.size(width, height)
        property real corner: Math.min(menu.radius, height / 2)
        property point pivot: menu.pivot
        property real zoom: menu.zoom
        property point captureOffset: Qt.point(underlay.cropX, underlay.cropY)
        property size captureSize: Qt.size(underlay.sourceRect.width, underlay.sourceRect.height)
        fragmentShader: "
            varying highp vec2 qt_TexCoord0;
            uniform sampler2D source;
            uniform lowp float qt_Opacity;
            uniform highp vec2 panel;
            uniform highp vec2 pivot;
            uniform highp float corner;
            uniform highp float zoom;
            uniform highp vec2 captureOffset;
            uniform highp vec2 captureSize;
            " + MenuBlur.shader + "
            void main() {
                highp vec2 p = qt_TexCoord0 * panel;
                highp vec2 q = abs(p - panel * 0.5) - (panel * 0.5 - corner);
                highp float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
                highp float alpha = clamp(0.5 - d, 0.0, 1.0) * qt_Opacity;
                if (alpha <= 0.0) { gl_FragColor = vec4(0.0); return; }
                highp vec2 pos = pivot + zoom * (p - pivot);
                highp float bevel = smoothstep(-15.0, 0.0, d);
                highp vec2 normal = normalize(p - panel * 0.5 + vec2(0.001));
                highp vec2 uv = (pos - captureOffset - 8.0 * bevel * normal) / captureSize;
                lowp vec3 color = blurMenu(uv, vec2(0.0, 1.0 / captureSize.y));
                color = mix(color, vec3(0.10,0.11,0.13), 0.46);
                color += vec3(0.11 * smoothstep(-2.0, 0.0, d) * (1.0 - 0.45 * normal.y));
                gl_FragColor = vec4(color * alpha, alpha);
            }"
    }

    Item {
        width: menu.width; height: menu.surfaceHeight
        clip: menu.primary && menu.exposed < 1
        Column {
            x: menu.pad
            y: menu.verticalPad
            width: menu.width - 2 * menu.pad
            Repeater {
                model: Math.min(10, menu.rows.length)
                delegate: Item {
                    id: rowItem
                    readonly property int absoluteIndex: index + Math.max(0, menu.index - 9)
                    readonly property var info: menu.rows[absoluteIndex] || ({})
                    readonly property bool selected: absoluteIndex === menu.index
                    readonly property bool focused: selected && !menu.inactive
                    width: parent.width
                    height: menu.rowH
                    property real lift: focused ? 1 : 0
                    Behavior on lift { NumberAnimation { duration: 135; easing.type: Easing.OutQuad } }
                    Item {
                        anchors.fill: parent
                        transformOrigin: Item.Center
                        scale: 1 + 0.019 * rowItem.lift
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width
                            height: menu.rowH + 6.5 * rowItem.lift
                            radius: height / 2
                            antialiasing: true
                            color: rowItem.info.red ? '#ff2039' : 'white'
                            opacity: rowItem.focused ? 1 : rowItem.selected ? 0.12 : 0
                        }
                        Row {
                            x: 14
                            height: parent.height
                            spacing: 12
                            // Reserve the parent menu icon column for Move to.
                            Item { visible: rowItem.info.id === 'move'; width: 40; height: 1 }
                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 40; height: 40
                                visible: !!rowItem.info.glyph && rowItem.info.glyph !== 'edit' && rowItem.info.glyph !== 'delete'
                                name: rowItem.info.glyph ? 'menu-' + rowItem.info.glyph : ''
                                focusVariant: rowItem.focused
                                color: rowItem.info.red ? (rowItem.focused ? 'white' : '#ff2039') : rowItem.focused ? '#1c1c1e' : 'white'
                            }
                            Item {
                                visible: rowItem.info.glyph === 'edit' || rowItem.info.glyph === 'delete' || rowItem.info.id === 'new'
                                width: 40; height: 40; anchors.verticalCenter: parent.verticalCenter
                                readonly property bool remove: rowItem.info.glyph === 'delete'
                                readonly property bool circle: remove || rowItem.info.id === 'new'
                                readonly property color ink: remove ? (rowItem.focused ? 'white' : '#ff2039') : rowItem.focused ? '#1c1c1e' : 'white'
                                Rectangle {
                                    anchors.centerIn: parent; width: parent.circle ? 29 : 34; height: parent.circle ? 29 : 23
                                    color: 'transparent'; radius: parent.circle ? 15 : 4
                                    border.width: 3; border.color: parent.ink
                                }
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: parent.circle ? 19 : 34; width: parent.circle ? 14 : 19; height: 3; radius: 1
                                    color: parent.ink
                                }
                                Rectangle {
                                    anchors.centerIn: parent; width: 3; height: 14; radius: 1
                                    visible: rowItem.info.id === 'new'; color: parent.ink
                                }
                                Rectangle {
                                    anchors.centerIn: parent; width: 24; height: 13; radius: 1
                                    visible: rowItem.info.glyph === 'edit'; color: parent.ink
                                }
                            }
                            Text {
                                width: menu.width - 148; elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                                text: rowItem.info.label || ''
                                font.family: Style.face(text); font.weight: Font.Medium; font.pixelSize: 25
                                color: rowItem.info.red ? (rowItem.focused ? 'white' : '#ff2039') : rowItem.focused ? '#1c1c1e' : 'white'
                            }
                        }
                        Text {
                            anchors.right: parent.right; anchors.rightMargin: 24; anchors.verticalCenter: parent.verticalCenter
                            visible: rowItem.info.id === 'move'; text: '›'; font.pixelSize: 30
                            color: rowItem.focused ? '#1c1c1e' : 'white'
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onPositionChanged: menu.hovered(rowItem.absoluteIndex)
                        onClicked: menu.activated(rowItem.absoluteIndex)
                    }
                }
            }
        }
    }
}
