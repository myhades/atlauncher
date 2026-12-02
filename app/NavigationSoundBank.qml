import QtQuick 2.9
import QtQml.Models 2.2
import Qt.labs.folderlistmodel 2.1
import QtMultimedia 5.0

Item {
    id: bank
    property url directory
    Instantiator {
        id: effects
        model: FolderListModel {
            folder: bank.directory
            showDirs: false
            nameFilters: ["focus_change_app_icon.wav", "focus_change_small.wav", "focus_change_large.wav",
                          "navigation_push.wav", "navigation_pop.wav"]
        }
        delegate: SoundEffect {
            objectName: fileBaseName
            source: fileURL
        }
    }
    function play(cue) {
        for (var i = 0; i < effects.count; i++) {
            var effect = effects.objectAt(i);
            if (effect && effect.objectName === cue && effect.status === SoundEffect.Ready) {
                effect.play();
                return;
            }
        }
    }
}
