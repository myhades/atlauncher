pragma Singleton
import QtQuick 2.9
import "."

/* ATLauncher's typeface. Inter is bundled (SIL OFL). If you install Apple's SF Pro Display yourself (it is not bundled:
   Apple's license doesn't allow redistributing it), ATLauncher uses it instead: put SF-Pro-Display-Regular, -Medium,
   -Semibold and -Bold (.otf as Apple ships them, or .ttf) in /var/lib/atlauncher/fonts on the TV, or in app/userfonts for
   the desktop preview. Style.face selects the text family. Glyph.qml uses the installed SF Pro symbols. */
QtObject {
    id: style
    readonly property var hostFonts: typeof launcherFonts === 'undefined' ? null : launcherFonts
    readonly property string userFonts: Qt.platform.os === 'linux' ? 'file:///var/lib/atlauncher/fonts/' : Qt.resolvedUrl('userfonts/')
    // SF Pro is used only when its regular weight loaded (the others are optional).
    readonly property bool sfPro: sfRegularOtf.status === FontLoader.Ready || sfRegularTtf.status === FontLoader.Ready
    readonly property string font: sfPro ? (sfRegularOtf.status === FontLoader.Ready ? sfRegularOtf.name : sfRegularTtf.name) : inter.name

    readonly property string chineseFamily: Ui.language === "zh-Hant" ? "PingFangTC" : "PingFangSC"
    function privateFont(file) {
        return hostFonts ? (hostFonts.files[file] || '') : userFonts + file;
    }
    // Match mixed text by glyph. Latin letters and digits retain their UI font and weight.
    function face(value) {
        if (!/[\u3000-\u303f\u3400-\u9fff\uf900-\ufaff\uff00-\uffef]/.test(String(value))) return font;
        var family = chineseRegular.status === FontLoader.Ready ? chineseRegular.name :
            (Ui.language === "zh-Hant" ? "PingFang TC" : "PingFang SC");
        var families = [font];
        if (chineseUIRegular.status === FontLoader.Ready) families.push(chineseUIRegular.name);
        families.push(family);
        return families.join(", ");
    }
    function chineseUISource(weight) {
        var region = Ui.language === "zh-Hant" ? "TC" : "SC";
        return privateFont("ShelfUI" + region + "-" + weight + ".ttf");
    }
    function chineseSource(weight) {
        return !(hostFonts && hostFonts.fullChinese) ? privateFont(chineseFamily + "-" + weight + ".ttf") : "";
    }

    /* SF Symbols, drawn from the SF Pro font you installed (its private-use characters), in place of the bundled Lucide
       icons. Codepoints of the symbols ATLauncher uses (SF Pro Display 21.x): */
    readonly property var symbols: ({
        'system': 0x10035F,      // gear
        'apps': 0x1001F7,        // square.grid.2x2
        'shelf': 0x1003B2,       // tv
        'checkmark': 0x100185,
        'menu-system': 0x10035F, // gear
        'menu-edit': 0x1003B2,   // tv
        'look': 0x100003,        // circle.lefthalf.filled
        'tv': 0x100306,          // slider.horizontal.3
        'move': 0x1009D0,        // arrow.up.and.down.and.arrow.left.and.right
        'restart': 0x100148,     // arrow.clockwise
        'info': 0x100174,        // info.circle
        'chevron-up': 0x100190,  // chevron.compact.up
        'menu-quit': 0x100050,   // xmark.circle
        'menu-delete': 0x10004E, // minus.circle
        'airplay': 0x100461,     // airplayvideo
        'user': 0x10026A         // person.fill
    })
    // The character for a symbol name, or '' (then the Lucide picture is used).
    function symbol(name) {
        var cp = sfPro ? symbols[name] : undefined;
        if (!cp) return '';
        cp -= 0x10000;   // UTF-16 surrogate pair
        return String.fromCharCode(0xD800 + (cp >> 10), 0xDC00 + (cp & 0x3FF));
    }

    property list<QtObject> loaders: [
        FontLoader { id: chineseUIRegular; source: style.chineseUISource("Regular") },
        FontLoader { source: style.chineseUISource("Medium") },
        FontLoader { source: style.chineseUISource("Semibold") },
        FontLoader { source: style.chineseUISource("Bold") },
        FontLoader { id: chineseRegular; source: style.chineseSource("Regular") },
        FontLoader { source: style.chineseSource("Medium") },
        FontLoader { source: style.chineseSource("Semibold") },
        FontLoader { id: inter; source: 'fonts/Inter-Regular.ttf' },
        FontLoader { source: 'fonts/Inter-Medium.ttf' },
        FontLoader { source: 'fonts/Inter-SemiBold.ttf' },
        FontLoader { source: 'fonts/Inter-Bold.ttf' },
        FontLoader { id: sfRegularOtf; source: style.privateFont('SF-Pro-Display-Regular.otf') },
        FontLoader { id: sfRegularTtf; source: style.privateFont('SF-Pro-Display-Regular.ttf') },
        FontLoader { source: style.privateFont('SF-Pro-Display-Medium.otf') },
        FontLoader { source: style.privateFont('SF-Pro-Display-Medium.ttf') },
        FontLoader { source: style.privateFont('SF-Pro-Display-Semibold.otf') },
        FontLoader { source: style.privateFont('SF-Pro-Display-Semibold.ttf') },
        FontLoader { source: style.privateFont('SF-Pro-Display-Bold.otf') },
        FontLoader { source: style.privateFont('SF-Pro-Display-Bold.ttf') }
    ]
}
