import QtQuick 2.9
import "ShelfMotion.js" as Motion

Item {
    id: root
    width: 1920; height: 1080
    property real frostLevel: 0
    property bool covered: false
    property int dissolveMs: 550
    property size artSize: Qt.size(1920, 1080)

    property int frontIndex: 0
    readonly property var front: frontIndex === 0 ? l0 : l1
    readonly property var back: frontIndex === 0 ? l1 : l0
    readonly property real mix: front.progress
    readonly property var firstScene: l0.scene
    readonly property var secondScene: l1.scene
    readonly property real firstOffset: l0.offset
    readonly property real secondOffset: l1.offset
    property var shownScene: null
    property var pending: null
    property var queued: null

    signal shown(var scene)

    function discardPending() {
        queued = null;
        if (pending) {
            pending = null;
            back.visible = false;
        }
    }
    function show(scene) {
        if (shownScene && scene.key === shownScene.key) {
            discardPending();
            if (scene.items !== shownScene.items || scene.item !== shownScene.item || scene.mark !== shownScene.mark) {
                front.scene = scene;
                shownScene = scene;
                shown(scene);
            }
            return;
        }
        if (fade.running) { queued = scene; return; }
        if (pending && pending.key === scene.key) return;
        discardPending();
        var target = back;
        target.progress = 0;
        target.visible = true;
        target.z = 0;
        target.gradient = scene.gradient || null;
        target.src = scene.src || '';
        pending = scene;
        checkReady(target);
    }
    function checkReady(target) {
        if (!pending || target !== back) return;
        if (target.failed) { discardPending(); return; }
        if (!target.ready) return;
        var scene = pending, previous = shownScene;
        pending = null;
        var dir = 0;
        if (previous && scene.horizontal && previous.slot >= 0 && scene.slot >= 0) {
            if (previous.appId === scene.appId) {
                if (!previous.item && scene.item) dir = front.direction;
            } else if (scene.slot !== previous.slot) dir = scene.slot > previous.slot ? 1 : -1;
        }
        target.beginEntry(dir);
        target.z = 1;
        front.z = 0;
        target.scene = scene;
        frontIndex = target === l0 ? 0 : 1;
        shownScene = scene;
        if (previous) {
            fade.target = target;
            fade.duration = dir ? Motion.fadeMs : dissolveMs;
            fade.easing.type = dir ? Easing.Bezier : Easing.InOutSine;
            if (dir) fade.easing.bezierCurve = Motion.fadeCurve;
            fade.start();
        } else target.progress = 1;
        shown(scene);
    }
    NumberAnimation {
        id: fade
        property: "progress"; from: 0; to: 1
        easing.type: Easing.InOutSine
        onStopped: {
            root.back.visible = false;
            if (root.queued) { var next = root.queued; root.queued = null; root.show(next); }
        }
    }

    SceneLayer {
        id: l0; frostLevel: root.frostLevel; covered: root.covered; artSize: root.artSize
        onReadyChanged: root.checkReady(l0)
        onFailedChanged: root.checkReady(l0)
    }
    SceneLayer {
        id: l1; frostLevel: root.frostLevel; covered: root.covered; artSize: root.artSize; visible: false
        onReadyChanged: root.checkReady(l1)
        onFailedChanged: root.checkReady(l1)
    }
}
