pragma Singleton
import QtQuick 2.9
/* Load the packaged UI faces. The desktop host also registers the full Chinese collection for poster text. */
QtObject {
    id: style
    readonly property string font: sfRegular.name

    // Match mixed text by glyph. Latin letters and digits retain their UI font and weight.
    function face(value) {
        if (!/[\u3000-\u303f\u3400-\u9fff\uf900-\ufaff\uff00-\uffef]/.test(String(value))) return font;
        var families = [font, chineseUIRegular.name, Ui.language === "zh-Hant" ? "PingFang TC" : "PingFang SC"];
        return families.join(", ");
    }
    function chineseUISource(weight) {
        var region = Ui.language === "zh-Hant" ? "TC" : "SC";
        return Qt.resolvedUrl("../../assets/fonts/ShelfUI" + region + "-" + weight + ".ttf");
    }

    // Codepoints in the bundled SF Pro Display font.
    readonly property var symbols: ({
        'checkmark': 0x100185,
        'menu-system': 0x10035F, // gear
        'menu-quit': 0x100050    // xmark.circle
    })
    function symbol(name) {
        var cp = symbols[name];
        if (!cp) return '';
        cp -= 0x10000;   // UTF-16 surrogate pair
        return String.fromCharCode(0xD800 + (cp >> 10), 0xDC00 + (cp & 0x3FF));
    }

    property list<QtObject> loaders: [
        FontLoader { id: chineseUIRegular; source: style.chineseUISource("Regular") },
        FontLoader { source: style.chineseUISource("Medium") },
        FontLoader { source: style.chineseUISource("Semibold") },
        FontLoader { source: style.chineseUISource("Bold") },
        FontLoader { id: sfRegular; source: '../../assets/fonts/SF-Pro-Display-Regular.otf' },
        FontLoader { source: '../../assets/fonts/SF-Pro-Display-Medium.otf' },
        FontLoader { source: '../../assets/fonts/SF-Pro-Display-Semibold.otf' },
        FontLoader { source: '../../assets/fonts/SF-Pro-Display-Bold.otf' }
    ]
}
