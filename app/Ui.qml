pragma Singleton
import QtQuick 2.9
import "Messages.js" as Messages
import "Catalog.js" as Catalog

QtObject {
    property string language: "en"
    property string region: ""
    readonly property var choices: ["en", "de", "zh-Hans", "zh-Hant", "auto"]

    function text(source, first, second) { return Messages.format(language, source, first, second, region); }
    function genres(names, ids) { return Messages.genres(language, names, ids); }
    function languageName(value) {
        var names = {"en": "English", "de": "Deutsch", "zh-Hans": "简体中文", "zh-Hant": "繁體中文"};
        return Object.prototype.hasOwnProperty.call(names, value) ? names[value] : text("Follow TV language");
    }
    function localizedLanguageName(tag) {
        var names = {"en": "English", "de": "German", "zh-Hans": "Simplified Chinese", "zh-Hant": "Traditional Chinese"};
        return text(names[tag] || "Follow TV language");
    }
    function appName(app) {
        return !app ? "" : app.id === Catalog.SETTINGS_ID ? text("Settings") : app.name || "";
    }
}
