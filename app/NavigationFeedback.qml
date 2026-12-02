import QtQuick 2.9

// Observe the settled selection once per input event. Opening a page also selects its
// first row, but only the navigation cue should play for that action.
Loader {
    id: feedback
    property url directory
    property string route
    property int menuDepth: 0
    property string selection
    property string focusCue
    property real focusX: 0.5   // Normalized horizontal center of the destination.
    property double lastFocus: 0
    property int film: -1
    property bool foreground: true
    property bool silent: !foreground
    property var previous: null
    readonly property var player: typeof previewNavigationSounds !== 'undefined' ? previewNavigationSounds : item
    active: typeof previewNavigationSounds === 'undefined'
    source: "NavigationSoundBank.qml"
    // Let the longest navigation tail finish, then release the device to the
    // foreground app (which might be switching the TV to a movie audio format).
    Timer {
        interval: 1200
        running: !feedback.foreground
        onTriggered: if (feedback.player) feedback.player.setAudible(false)
    }
    onForegroundChanged: if (foreground && player) player.setAudible(true)
    onLoaded: item.directory = Qt.binding(function () { return feedback.directory; })
    onRouteChanged: Qt.callLater(settle)
    onMenuDepthChanged: Qt.callLater(settle)
    onSelectionChanged: Qt.callLater(settle)
    onFilmChanged: Qt.callLater(settle)
    Component.onCompleted: Qt.callLater(settle)

    function focusSound(cue, x) {
        var now = Date.now(), interval = now - lastFocus;
        if (interval >= 0 && interval < 45) return;
        lastFocus = now;
        // Per-onset gain, leaving existing tails alone. Recover to the authored
        // level after a pause. These tuning values are local to the launcher.
        var t = interval < 0 ? 1 : Math.max(0, Math.min(1, (interval - 65) / 355));
        var gain = Math.pow(10, -5 * (1 - t * t * (3 - 2 * t)) / 20);
        var pan = 0.38 * Math.max(-1, Math.min(1, 2 * x - 1));
        player.play(cue, gain * (1 - Math.max(0, pan)), gain * (1 + Math.min(0, pan)));
    }

    function settle() {
        var before = previous;
        previous = { route: route, menuDepth: menuDepth, selection: selection, film: film };
        if (!before || silent || !player) return;
        if (before.route !== route) {
            var returning = (before.route + "/").indexOf(route + "/") === 0;
            lastFocus = 0;
            player.play(returning ? "navigation_pop" : "navigation_push", 1, 1);
            return;
        }
        // Opening or dismissing a context menu assigns focus as part of the transition.
        if (before.menuDepth !== menuDepth) return;
        if (film >= 0 && film !== before.film) {
            focusSound("focus_change_large", 0.5);
        } else if (selection !== before.selection && focusCue) {
            focusSound(focusCue, focusX);
        }
    }
}
