import QtQuick 2.9

// Work in scene pixels so the same material has the same footprint at every output scale.
Item {
    id: material
    property Item scene
    property real spread: 1.06
    property real contrast: 0.56
    property real lift: 0.188
    property real chroma: 0.78
    readonly property alias texture: output
    readonly property alias halfTexture: capture
    readonly property alias quarterTexture: quarter
    readonly property alias eighthTexture: eighth
    readonly property alias coarseTexture: small
    function level(divisor) {
        return Qt.size(Math.max(1, Math.ceil(width / divisor)), Math.max(1, Math.ceil(height / divisor)));
    }
    ShaderEffectSource {
        id: capture
        sourceItem: material.scene
        textureSize: material.level(2)
        smooth: true; visible: false
    }
    BlurPass { id: quarter; inputTexture: capture; textureSize: material.level(4); spread: material.spread }
    BlurPass { id: eighth; inputTexture: quarter; textureSize: material.level(8); spread: material.spread }
    BlurPass { id: small; inputTexture: eighth; textureSize: material.level(16); spread: material.spread }
    BlurPass { id: smallest; inputTexture: small; textureSize: material.level(32); spread: material.spread }
    BlurPass { id: wide; up: true; inputTexture: smallest; textureSize: small.textureSize; spread: material.spread }
    BlurPass { id: medium; up: true; inputTexture: wide; textureSize: eighth.textureSize; spread: material.spread }
    BlurPass {
        id: output
        anchors.fill: parent; visible: true; up: true
        inputTexture: medium; textureSize: quarter.textureSize; spread: material.spread
        grade: Qt.vector3d(material.contrast, material.lift, material.chroma)
    }
}
