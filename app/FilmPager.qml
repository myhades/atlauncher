import QtQuick 2.9
import "."

Item {
    id: pager
    anchors.fill: parent
    property bool onScreen: false
    property int count: 0
    property var background
    // Follow the image behind the dots, including when a turn reverses or another image is queued.
    readonly property var centerScene: background && (background.pageDirection && background.pageProgress < 0.5
        ? background.back.scene : background.front.scene)
    readonly property int centerIndex: centerScene && centerScene.pageIndex !== undefined ? centerScene.pageIndex : -1
    property int current: -1
    onCenterIndexChanged: {
        if (background && background.pageDirection && onScreen) handoff.restart();
        else { handoff.stop(); current = centerIndex; }
    }
    Timer {
        id: handoff
        // The new dot appears one or two rendered frames after the edge passes it.
        interval: 25
        onTriggered: pager.current = pager.centerIndex
    }
    signal navigate(int step)
    opacity: onScreen && count > 1 ? 1 : 0
    visible: opacity > 0
    enabled: onScreen && count > 1
    Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.InOutQuad } }

    Repeater {
        model: [-1, 1]
        Item {
            width: 80; height: 86
            x: modelData < 0 ? 84 : pager.width - 84 - width
            anchors.verticalCenter: parent.verticalCenter
            Canvas {
                anchors.centerIn: parent; width: 28; height: 38
                rotation: modelData < 0 ? 180 : 0
                onPaint: {
                    var c = getContext('2d'); c.clearRect(0,0,width,height);
                    c.beginPath(); c.moveTo(8,7); c.lineTo(20,19); c.lineTo(8,31);
                    c.lineWidth = 3.5; c.lineJoin = c.lineCap = 'round'; c.strokeStyle = 'white'; c.stroke();
                }
            }
            MouseArea { anchors.fill: parent; onClicked: pager.navigate(modelData) }
        }
    }
    Glass {
        id: capsule
        width: dots.width + 32; height: 36; radius: height / 2
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - 20
        liquid: 0; showRim: false; frosted: 1; dark: 0.64
        sharpA: background.back.sharp; sharpB: background.front.sharp
        frostA: background.back.frost; frostB: background.front.frost
        lightA: background.back.brightness; lightB: background.front.brightness
        shiftA: background.back.pictureShift; shiftB: background.front.pictureShift
        fade: background.mix; pageEdge: background.pageEdge; pageDirection: background.pageDirection
        Row {
            id: dots; anchors.centerIn: parent; spacing: 12
            Repeater {
                model: pager.count
                Rectangle {
                    id: dot
                    width: 9; height: 9; radius: 4.5; color: 'white'
                    opacity: 0.25
                    states: State {
                        name: "lit"; when: index === pager.current
                        PropertyChanges { target: dot; opacity: 1 }
                    }
                    transitions: Transition {
                        from: "lit"; to: ""
                        NumberAnimation { property: "opacity"; duration: 250; easing.type: Easing.OutSine }
                    }
                }
            }
        }
    }
}
