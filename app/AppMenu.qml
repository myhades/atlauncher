import QtQuick 2.9
import "."
import "MenuBlur.js" as MenuBlur
import "GlassLighting.js" as Lighting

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
    property real blurScale: 1
    property real refraction: 8
    property real zoom: 0.52
    property real reveal: 0
    // The submenu takes focus from its parent without restarting the parent's entrance.
    readonly property real depthScale: 1 - 0.01 * recess.progress
    TimedBlend { id: recess; active: menu.primary && menu.inactive; inMs: 150; outMs: 210 }
    readonly property real displayZoom: zoom * depthScale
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
    readonly property int pad: primary ? 22 : 16
    readonly property real radius: rowH / 2 + pad
    width: primary ? 472 : 438
    height: verticalPad * 2 + Math.min(rows.length, 10) * rowH

    signal activated(int row)
    signal hovered(int row)

    opacity: reveal
    transform: Scale { origin.x: menu.pivot.x; origin.y: menu.pivot.y; xScale: menu.displayZoom; yScale: menu.displayZoom }
    enabled: shown
    visible: opacity > 0

    Shadow { shapeW: menu.width; shapeH: menu.surfaceHeight; radius: menu.radius; blur: 50; dy: 24; strength: 0.4 }
    // Capture only the covered area. The submenu's source includes the parent menu.
    GlassSample {
        id: underlay
        blurScale: menu.blurScale
        readonly property int bleed: Math.ceil(14 * blurScale + Math.abs(menu.refraction) + 14)
        readonly property real cropX: Math.min(0, menu.pivot.x) - bleed
        readonly property real cropY: Math.min(0, menu.pivot.y) - bleed
        lensRect: Qt.rect(menu.pivot.x * (1 - menu.displayZoom) - cropX,
                          menu.pivot.y * (1 - menu.displayZoom) - cropY,
                          menu.width * menu.displayZoom, menu.surfaceHeight * menu.displayZoom)
        corner: Math.min(menu.radius, menu.surfaceHeight / 2) * menu.displayZoom
        band: 15 * menu.displayZoom
        bend: menu.refraction * menu.displayZoom
        sceneSource: menu.visible ? menu.sceneSource : null
        captureRect: Qt.rect(menu.x + cropX, menu.y + cropY,
                             Math.max(menu.width, menu.pivot.x) + bleed - cropX,
                             Math.max(menu.height, menu.pivot.y) + bleed - cropY)
    }
    ShaderEffect {
        width: menu.width; height: menu.surfaceHeight
        property variant source: underlay
        property variant sharp: underlay.sharp
        property real blurScale: underlay.blurScale
        property size panel: Qt.size(width, height)
        property real corner: Math.min(menu.radius, height / 2)
        property point pivot: menu.pivot
        property real zoom: menu.displayZoom
        property point captureOffset: Qt.point(underlay.cropX, underlay.cropY)
        property size captureSize: Qt.size(underlay.captureRect.width, underlay.captureRect.height)
        fragmentShader: "
            varying highp vec2 qt_TexCoord0;
            uniform sampler2D source;
            uniform sampler2D sharp;
            uniform highp float blurScale;
            uniform lowp float qt_Opacity;
            uniform highp vec2 panel;
            uniform highp vec2 pivot;
            uniform highp float corner;
            uniform highp float zoom;
            uniform highp vec2 captureOffset;
            uniform highp vec2 captureSize;
            " + MenuBlur.shader + Lighting.shader + "
            void main() {
                highp vec2 p = qt_TexCoord0 * panel;
                highp vec2 q = abs(p - panel * 0.5) - (panel * 0.5 - corner);
                highp float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
                highp float alpha = clamp(0.5 - d, 0.0, 1.0) * qt_Opacity;
                if (alpha <= 0.0) { gl_FragColor = vec4(0.0); return; }
                highp vec2 pos = pivot + zoom * (p - pivot);
                highp float depth = max(-d, 0.0);
                highp vec2 normal = glassNormal(q, sign(p - panel * 0.5));
                highp vec2 uv = (pos - captureOffset) / captureSize;
                lowp vec3 color = blurMenu(uv, vec2(0.0, blurScale / captureSize.y));
                color = panelGlass(color, sharp, uv, normal, depth);
                color = mix(color, vec3(0.10,0.11,0.13), 0.46);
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
                                width: rowItem.width - 116; elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                                text: rowItem.info.label || ''
                                font.family: Style.face(text); font.weight: Font.Medium; font.pixelSize: 25
                                color: rowItem.info.red ? (rowItem.focused ? 'white' : '#ff2039') : rowItem.focused ? '#1c1c1e' : 'white'
                            }
                        }
                        Item {
                            id: disclosure
                            anchors.right: parent.right; anchors.rightMargin: 13
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: 0.5
                            width: 12; height: 22
                            visible: rowItem.info.id === 'move'
                            Repeater {
                                model: disclosure.visible ? 2 : 0
                                Rectangle {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: index === 0 ? -4.5 : 4.5
                                    width: 15.6; height: 2.9; radius: height / 2
                                    rotation: index === 0 ? 45 : -45
                                    antialiasing: true
                                    color: rowItem.focused ? '#030303' : '#f4f4f4'
                                }
                            }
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
