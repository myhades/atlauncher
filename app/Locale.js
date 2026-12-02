.pragma library
.import "Regions.js" as Regions
.import "Messages.js" as Messages
/* Normalize the TV's locale values without changing its system settings. */
function effectiveRegion(prefs, tvRegion) {
    return Regions.code(prefs.tmdbRegion) || Regions.code(tvRegion) || 'US';
}
function language(value) {
    var text = String(value || '').replace(/_/g, '-');
    var chinese = /^zh-(hans|hant)(?:-([a-z]{2}))?(?:-|$)/i.exec(text);
    if (chinese) return 'zh-' + (chinese[2] ? chinese[2].toUpperCase() : chinese[1].toLowerCase() === 'hant' ? 'TW' : 'CN');
    if (!/^[a-z]{2,3}(-[A-Za-z]{2})?$/.test(text)) return 'en-US';
    var parts = text.split('-');
    return parts[0] + (parts[1] ? '-' + parts[1].toUpperCase() : '');
}
function options(prefs, tvRegion, tvLanguage) {
    var count = prefs.posterNumber;
    var market = effectiveRegion(prefs, tvRegion);
    var ui = Messages.resolve(prefs.uiLanguage, tvLanguage);
    var tvTag = language(tvLanguage);
    var lang;
    if (ui === 'zh-Hant') {
        var hk = market === 'HK' || market === 'MO' || (market !== 'TW' && (tvTag === 'zh-HK' || tvTag === 'zh-MO'));
        lang = hk ? 'zh-HK' : 'zh-TW';
    } else if (ui === 'zh-Hans') {
        lang = tvTag === 'zh-SG' ? 'zh-SG' : 'zh-CN';
    } else {
        lang = tvTag.indexOf(ui + '-') === 0 ? tvTag : (ui === 'de' ? 'de-DE' : 'en-US');
    }
    return { posterNumber: count >= 1 && count <= 10 && Math.floor(count) === count ? count : 4,
             region: market, language: lang };
}
function context(options) { return options.region + '|' + options.language + '|' + (options.posterNumber || 4); }
function clockMode(prefs) {
    if (prefs.clockMode === '12' || prefs.clockMode === '24') return prefs.clockMode;
    if (prefs.clockMode === 'auto') return 'auto';
    // Preserve a previously saved manual choice from the first clock settings release.
    return typeof prefs.clock12h === 'boolean' ? (prefs.clock12h ? '12' : '24') : 'auto';
}
function use12Hour(prefs, tvTimeFormat) {
    var mode = clockMode(prefs);
    return mode === '12' || (mode === 'auto' && tvTimeFormat === 'HH12');
}
