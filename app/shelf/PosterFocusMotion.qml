import QtQuick 2.9
import "../ui/FocusMotion.js" as Motion

Timer {
    property bool focused: false
    property bool pressed: false
    property real posterHeight
    property real amount: 0
    property real from: 0
    property double started: 0
    property real pressAmount: pressed ? 1 : 0
    readonly property real lift: -7 * amount
    readonly property real zoom: 1 + amount * (0.063 - 0.025 * pressAmount)
    readonly property real topOffset: lift - (zoom - 1) * posterHeight / 2

    interval: 1; repeat: true
    Behavior on pressAmount { NumberAnimation { duration: 100; easing.type: Easing.OutQuad } }
    onFocusedChanged: {
        from = amount;
        started = Date.now();
        restart();
    }
    onTriggered: {
        var progress = Motion.posterProgress(focused, Date.now() - started);
        amount = from + ((focused ? 1 : 0) - from) * progress;
        if (progress === 1) stop();
    }
}
