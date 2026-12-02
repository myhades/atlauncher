import QtQuick 2.9

// Observe the settled selection once per input event. Opening a page also selects its
// first row, but only the navigation cue should play for that action.
Loader {
    id: feedback
    property url directory
    property string route
    property string selection
    property string focusCue
    property int film: -1
    property bool silent: false
    property var previous: null
    readonly property var player: typeof previewNavigationSounds !== 'undefined' ? previewNavigationSounds : item
    active: typeof previewNavigationSounds === 'undefined'
    source: "NavigationSoundBank.qml"
    onLoaded: item.directory = Qt.binding(function () { return feedback.directory; })
    onRouteChanged: Qt.callLater(settle)
    onSelectionChanged: Qt.callLater(settle)
    onFilmChanged: Qt.callLater(settle)
    Component.onCompleted: Qt.callLater(settle)

    function settle() {
        var before = previous;
        previous = { route: route, selection: selection, film: film };
        if (!before || silent || !player) return;
        if (before.route !== route) {
            var returning = (before.route + "/").indexOf(route + "/") === 0;
            player.play(returning ? "navigation_pop" : "navigation_push");
        } else if (film >= 0 && film !== before.film) {
            player.play("focus_change_large");
        } else if (selection !== before.selection && focusCue) {
            player.play(focusCue);
        }
    }
}
