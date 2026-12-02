import QtQuick 2.9
import "FolderMotion.js" as Motion

Timer {
    id: clock
    property real value: 0
    property real initial: 0
    property real goal: 0
    property var samples: []
    property double begins: 0
    property real duration: 0
    property int settle: 0
    interval: 8; repeat: true
    signal finished()
    function travel(from, to, curve, delay, hold) {
        stop(); value = from;
        initial = from; goal = to; samples = curve;
        begins = Date.now() + delay;
        duration = curve[curve.length - 1][0] * Math.abs(to - from);
        settle = hold;
        start();
    }
    onTriggered: {
        var ms = Date.now() - begins;
        if (ms < 0) return;
        var full = samples[samples.length - 1][0];
        value = ms >= duration ? goal : initial + (goal - initial) * Motion.progress(samples, full * ms / duration);
        if (ms >= duration + settle) { stop(); finished(); }
    }
}
