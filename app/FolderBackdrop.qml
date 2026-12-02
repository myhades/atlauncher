import QtQuick 2.9
import QtQuick.Window 2.2
import QtGraphicalEffects 1.0

// Convolve a reduced copy of the scene. The blur footprint scales with the viewport.
Item {
    id: frost
    property Item scene
    property color veil: '#6b747780'
    Item {
        id: reduced
        // GaussianBlur takes its sampling step in device pixels, including on a scaled preview.
        readonly property real reduction: 6.8 * Screen.devicePixelRatio
        width: Math.max(1, Math.ceil(frost.width / reduction))
        height: Math.max(1, Math.ceil(frost.height / reduction))
        transformOrigin: Item.TopLeft
        transform: Scale { xScale: frost.width / reduced.width; yScale: frost.height / reduced.height }
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.ceil(frost.width / 6), Math.ceil(frost.height / 6))
        ShaderEffectSource {
            id: copy
            anchors.fill: parent
            sourceItem: frost.scene
            textureSize: reduced.layer.textureSize
            smooth: true
            visible: false
        }
        GaussianBlur {
            anchors.fill: parent
            source: copy
            radius: 24
            deviation: 8.5
            samples: 48
        }
    }
    Rectangle { anchors.fill: parent; color: frost.veil }
}
