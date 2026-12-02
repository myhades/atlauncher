import QtQuick 2.9

// Keep the text, buttons and artwork on the same side of a moving page boundary.
Item {
    id: viewport
    property var pictureLayer: null
    readonly property bool paging: !!pictureLayer && pictureLayer.paging
    property bool fullTravel: false
    default property alias contents: plane.data

    x: pictureLayer ? pictureLayer.clipLeft : 0
    width: pictureLayer ? pictureLayer.clipRight - x : 1920
    clip: paging
    visible: !!pictureLayer && pictureLayer.visible

    Item {
        id: plane
        readonly property real pageX: !viewport.pictureLayer ? 0 : viewport.fullTravel && viewport.paging ?
            (viewport.pictureLayer.onRight ? viewport.pictureLayer.clipLeft : viewport.pictureLayer.clipRight - width) :
            viewport.pictureLayer.offset
        x: pageX - viewport.x
        width: 1920; height: viewport.height
    }
}
