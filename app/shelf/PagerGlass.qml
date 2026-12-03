import QtQuick 2.9
import "../ui"
Glass {
    property var backdrop
    radius: height / 2
    liquid: 0; showRim: false; frosted: 1; dark: 0.64
    sharpA: backdrop.back.sharp; sharpB: backdrop.front.sharp
    frostA: backdrop.back.frost; frostB: backdrop.front.frost
    lightA: backdrop.back.brightness; lightB: backdrop.front.brightness
    shiftA: backdrop.back.pictureShift; shiftB: backdrop.front.pictureShift
    fade: backdrop.mix; pageEdge: backdrop.pageEdge; pageDirection: backdrop.pageDirection
}
