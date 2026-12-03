import QtQuick 2.9
import "../ui"
import "../data/Catalog.js" as Cat
import "../data/AppNameOrder.js" as AppNameOrder
import "../data/Locale.js" as Locale
import "../data/Regions.js" as Regions
import "../data/Messages.js" as Messages

QtObject {
    property var host
    property var view
    property var refreshTask
    property var clockDisplay
    property var hint

    function folderPage(id) {
        var folder = host.appById[id], rows = [];
        if (!folder) return { title: Ui.text('Folder'), rows: rows };
        folder.members.forEach(function (a) {
            rows.push({ label: Ui.appName(a), image: a.tile || a.icon, glyph: 'apps',
                act: function () { host.closeSettings(true); host.launch(a); } });
        });
        rows.push({ label: Ui.text('Rename Folder'), glyph: 'pencil', act: function () { host.renameFolder(folder); } });
        rows.push({ label: Ui.text('Move Apps Out'), glyph: 'move', page: 'ungroup:' + id });
        return { title: folder.name, rows: rows };
    }

    function settingsAppRows(system) {
        var state = host.storeState();
        return host.candidates.filter(function (app) { return app.id !== Cat.SETTINGS_ID && !!app.systemEntry === system; }).map(function (app) {
            var name = Ui.appName(app);
            var hidden = !!Cat.isHidden(app.id, state);
            return { label: name, appArtwork: app, page: 'app:' + app.id, value: host.visibilityLabel(!hidden),
                     hidden: hidden, sortKey: AppNameOrder.key(name) };
        }).sort(function (a, b) {
            return Number(a.hidden) - Number(b.hidden) || a.sortKey.localeCompare(b.sortKey) ||
                   a.label.localeCompare(b.label) || a.page.localeCompare(b.page);
        });
    }

    function pageFor(id) {
        if (id.indexOf('folder:') === 0) return folderPage(id);
        if (id.indexOf('ungroup:') === 0) {
            var folder = host.appById[id.slice(8)];
            return { title: Ui.text('Move to Home Screen'), rows: (folder ? folder.members : []).map(function (a) {
                return { label: Ui.appName(a), image: a.tile || a.icon, glyph: 'apps',
                    act: function () { host.closeSettings(true); host.moveToFolder(a, ''); } };
            }) };
        }
        if (id === 'top') {
            var sections = [
                { label: Ui.text('General'), page: 'preferences' },
                { label: Ui.text('Profiles and Accounts'), page: 'accounts' },
                { label: Ui.text('Video and Audio'), page: 'av' }
            ];
            if (host.onTv) sections.push({ label: Ui.text('Input Sources'), glyph: 'tv', page: 'sources' });
            sections.push({ label: Ui.text('Apps'), page: 'apps', glyph: 'apps' });
            if (host.onTv) sections.push({ label: Ui.text('System'), page: 'system', glyph: 'system' });
            return { title: Ui.text('Settings'), rows: sections };
        }
        if (id === 'accounts') return { title: Ui.text('Profiles and Accounts'), rows: [
            { group: Ui.text('Default'), label: Ui.text('Add Default Profile') },
            { group: Ui.text('Other'), label: Ui.text('Add New Profile') }
        ] };
        if (id === 'av') return { title: Ui.text('Video and Audio'), rows: [
            { group: Ui.text('Audio'), label: Ui.text('Navigation Clicks'), value: host.onOff(host.prefs.navigationClicks !== false),
              act: function () { host.setPref('navigationClicks', host.prefs.navigationClicks === false); host.refreshSettings(); } },
            { label: Ui.text('Sound Effects and Music'), value: host.onOff(host.prefs.soundEffectsAndMusic !== false),
              act: function () { host.setPref('soundEffectsAndMusic', host.prefs.soundEffectsAndMusic === false); host.refreshSettings(); } }
        ] };
        if (id === 'preferences') return { title: Ui.text('General'), rows: [
            { label: Ui.text('About'), page: 'about' },
            { label: Ui.text('Appearance'), value: Ui.text(host.prefs.appearance || 'Automatic'),
              note: Ui.text('Change the appearance of backgrounds and menus.'),
              choices: ['Automatic', 'Light', 'Dark'], current: host.prefs.appearance || 'Automatic',
              choiceNote: function () { return Ui.text('Select Light or Dark to change the appearance of backgrounds and menus. Select Automatic to change the appearance to Dark at night, and Light during the day.'); },
              choose: function (v) { host.setPref('appearance', v); } },
            { group: Ui.text('Language & Region'), label: Ui.text('Language'), value: Ui.localizedLanguageName(Ui.language),
              illustration: 'globe', choices: Messages.languageChoices(Ui.language),
              current: !host.prefs.uiLanguage || host.prefs.uiLanguage === 'auto' ? 'auto' : Ui.language,
              format: function (tag) { return Ui.languageName(tag); },
              formatDetail: function (tag) {
                  var translation = Ui.localizedLanguageName(tag === 'auto' ? Messages.resolve('auto', host.tvLanguage) : tag);
                  return tag === Ui.language || translation === Ui.languageName(tag) ? '' : translation;
              },
              choose: function (tag) { host.setPref('uiLanguage', tag); host.applyLocale(); } },
            { label: Ui.text('Region'), value: host.regionLabel(Regions.code(host.prefs.tmdbRegion) || 'auto'),
              choices: Regions.choices(Locale.effectiveRegion(host.prefs, host.tvRegion), Ui.language),
              current: Regions.code(host.prefs.tmdbRegion) || 'auto', format: host.regionLabel,
              choose: function (code) { host.setPref('tmdbRegion', code); host.applyLocale(); } },
            { label: Ui.text('Time Format'), value: Locale.use12Hour(host.prefs, host.tvTimeFormat) ? Ui.text('12-Hour') : Ui.text('24-Hour'),
              act: function () { host.setPref('clockMode', Locale.use12Hour(host.prefs, host.tvTimeFormat) ? '24' : '12'); clockDisplay.update(); host.refreshSettings(); } },
            { group: Ui.text('Home Screen'), label: Ui.text('Settings App'), value: Ui.text(host.prefs.settingsDestination || 'System Settings'),
              note: Ui.text('Choose what the Settings app opens.'),
              choices: ['System Settings', 'Quick Settings', 'Launcher Settings'], current: host.prefs.settingsDestination || 'System Settings',
              choiceNote: function (v) {
                  return v === 'System Settings' || v === 'Quick Settings' ? Ui.text('Press and hold the Settings app to open Launcher Settings.') : '';
              },
              choose: function (v) { host.setPref('settingsDestination', v); } }
        ] };
        if (id === 'about') return { title: Ui.text('About'), rows: [
            { label: 'ATLauncher', value: host.version || '', note: (host.onTv ?
                Ui.text('A Home Screen for this TV, inspired by Apple TV. Not affiliated with LG, Apple or the apps shown.') :
                Ui.text('A Home Screen for this Mac.')) + ' ' + host.tmdbNotice },
            { label: 'GitHub', value: 'ratelimits/atlauncher', note: 'github.com/ratelimits/atlauncher' }
        ] };
        if (id === 'sources') return { title: Ui.text('Input Sources'), rows: host.sources.map(function (d) {
            var pref = host.sourcePref(d.id), name = pref.name || d.label;
            return { label: name, value: host.sourceVisibilityLabel(pref.mode), page: 'source:' + d.id,
                     glyph: 'tv', note: Ui.text(d.connected ? '“%1” is connected.' : '“%1” is disconnected.', name) };
        }) };
        if (id.indexOf('source:') === 0) {
            var sourceId = id.slice(7), d = host.sources.filter(function (item) { return item.id === sourceId; })[0];
            if (!d) return { title: Ui.text('Input Sources'), rows: [] };
            var pref = host.sourcePref(sourceId), mode = pref.mode || 'Automatic';
            return { title: pref.name || d.label, rows: [
                { label: Ui.text('Visibility'), value: host.sourceVisibilityLabel(mode), glyph: 'tv', note: Ui.text('Automatic shows this input while a device is connected.'),
                  choices: ['Automatic', 'On', 'Off'], current: mode, format: host.sourceVisibilityLabel,
                  choose: function (v) { host.changeSource(sourceId, 'mode', v); } },
                { label: Ui.text('Rename'), value: pref.name || d.label, glyph: 'tv', note: Ui.text('Leave blank to use the system name.'),
                  input: { title: Ui.text('Rename Input'), text: pref.name || d.label, limit: 64,
                      save: function (value) { host.changeSource(sourceId, 'name', value); } } }
            ] };
        }
        if (id === 'lg-apps') return { title: Ui.text('More System Apps'), rows: settingsAppRows(true) };
        if (id === 'apps') {
            var rows = [];
            if (host.onTv) rows.push({ group: Ui.text('Icon Sources'), label: Ui.text('Update Icon Resources'), glyph: 'apps',
                note: Ui.text('Refresh App Store icons and the project’s built-in icons.'), busy: refreshTask.busy,
                readOnly: refreshTask.busy, act: host.updateIconResources });
            rows.push(
                { group: host.onTv ? '' : Ui.text('Icon Sources'), label: Ui.text('App Store'), value: host.onOff(host.prefs.storeIcons !== false), glyph: 'apps',
                  note: Ui.text('Use icons from the App Store.'),
                  act: function () { host.setPref('storeIcons', host.prefs.storeIcons === false); host.updateApps(); host.refreshSettings(); } },
                { label: Ui.text('Built-in'), value: host.onOff(host.prefs.layeredArtwork !== false), glyph: 'look',
                  note: Ui.text('Use the project’s built-in icons.'),
                  act: function () { host.setPref('layeredArtwork', host.prefs.layeredArtwork === false); host.updateApps(); host.refreshSettings(); } },
                { group: Ui.text('Top Shelf'), label: Ui.text('Movies and Shows'), value: host.tmdbKey ? host.onOff(!host.prefs.tmdbOff) : Ui.text('No API key'), glyph: 'shelf',
                  act: function () { host.setPref('tmdbOff', !host.prefs.tmdbOff); host.armReveal(); host.render(true); host.refreshSettings(); } },
                { label: Ui.text('Poster Number'), value: String(host.localeOptions().posterNumber), glyph: 'shelf',
                  choices: [1,2,3,4,5,6,7,8,9,10], current: host.localeOptions().posterNumber,
                  choose: function (v) {
                      host.setPref('posterNumber', v);
                      host.page = 0; host.card = 0; host.applyLocale();
                  } },
                { label: Ui.text('Swipe Up Hint'), value: Ui.text(hint.full ? 'Full' : 'Arrow'), glyph: 'shelf',
                  choices: ['arrow','full'], current: hint.full ? 'full' : 'arrow',
                  format: function (v) { return Ui.text(v === 'full' ? 'Full' : 'Arrow'); },
                  choose: function (v) { host.setPref('shelfHint', v); } }
            );
            var appRows = settingsAppRows(false);
            if (appRows.length) appRows[0].group = Ui.text('Applications');
            rows = rows.concat(appRows);
            if (host.onTv && host.candidates.some(function (app) { return app.systemEntry; }))
                rows.push({ group: Ui.text('System'), label: Ui.text('More System Apps'), page: 'lg-apps', glyph: 'tv' });
            return { title: Ui.text('Apps'), rows: rows };
        }
        if (id.indexOf('app:') === 0) return appPage(id.slice(4));
        return { title: Ui.text('System'), rows: [
            { label: Ui.text('Open System Settings'), act: host.openTvSettings },
            { label: Ui.text('Open System Home'), act: host.restartIntoLgHome,
              note: host.asHome ? Ui.text('The TV will restart into the system Home Screen. The next restart returns to ATLauncher.') : '' }
        ] };
    }

    function appPage(id) {
        var app = host.candidates.filter(function (a) { return a.id === id; })[0];
        if (!app) return { title: Ui.text('Apps'), rows: [] };
        var hidden = host.isHidden(app.id);
        var rows = [
            { label: Ui.text('Visibility'), value: host.visibilityLabel(!hidden),
              act: function () { host.setHidden(app.id, !hidden); host.updateApps(); host.refreshSettings(); } },
            { label: Ui.text('Icon Source'), readOnly: true, value: function () { return Ui.text(view.iconSourceFor(id)); } }
        ];
        if (host.runningIds.indexOf(app.id) >= 0 && !app.builtin) rows.push({ label: Ui.text('Quit App'), note: Ui.text('%1 is running. Press OK to quit it.', Ui.appName(app)),
            act: function () { host.askQuit(app, false); } });
        if (host.deletable(app)) rows.push({ label: Ui.text('Delete App'),
            note: Ui.text('Delete “%1” and its data from this TV.', Ui.appName(app)),
            act: function () { host.askDelete(app, false); } });
        return { title: Ui.appName(app), appArtwork: app, hideNotes: !!app.systemEntry, rows: rows };
    }

    function choicePage(owner, order) {
        return { title: owner.label, illustration: owner.illustration, twoLineRows: !!owner.formatDetail, rows: (order || owner.choices).map(function (v) {
            return { label: owner.format ? owner.format(v) : Ui.text(String(v)),
                     note: owner.choiceNote ? owner.choiceNote(v) : '',
                     detail: owner.formatDetail ? owner.formatDetail(v) : '', checked: v === owner.current,
                     pick: function () { owner.choose(v); } };
        }) };
    }
}
