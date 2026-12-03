import QtQuick 2.9
import "."
import QtQuick.Window 2.3
import "Catalog.js" as Cat
import "AppNameOrder.js" as AppNameOrder
import "Store.js" as Store
import "Tmdb.js" as Tmdb
import "Locale.js" as Locale
import "Regions.js" as Regions
import "Messages.js" as Messages
import "ShelfMotion.js" as Motion
import "FocusMotion.js" as FocusMotion

/* ATLauncher: a Home Screen for LG webOS TVs, inspired by Apple TV, native QtQuick (drawn on the GPU). Runs inside
   main.qml (the TV's WebOSWindow and luna calls) or preview.qml (a desktop window with stubs).
   Geometry: 6 columns of 250x150 icons, 48px gaps, 90px margins, 28px corners, 1.2x focus; Dock glass at
   x 39-1881 / y 784-1012, radius 66; the next row peeks at y 1053. */
Item {
    id: home
    width: 1920
    height: 1080
    focus: true

    // Provided by the host: luna.call(uri, payload, callback(result)) and the launch parameters.
    property var luna: null
    property string appId: 'com.ratelimits.atlauncher'
    property var launchParams: ({})
    property string version: ''
    // Test only ({"art": "4k"}): decode backdrops at 3840x2160 instead of 1920x1080.
    property bool art4k: false
    readonly property bool asHome: appId === Cat.ESCAPE_ID
    // 'tv' (LG webOS) or 'mac' (a desktop build: no LG settings, no installed-app list).
    property string platform: 'tv'
    readonly property bool onTv: platform === 'tv'

    readonly property int cols: Cat.COLS
    readonly property int tileW: 250
    readonly property int gap: 48
    readonly property int marginX: 90
    readonly property int dockTop: 823
    readonly property int gridTop: 1053
    readonly property int rowPitch: 259
    readonly property int cardW: 840
    readonly property int cardGap: 48
    readonly property int barX: 50
    readonly property int barY: 784

    // Delay only the request for new metadata. Decoded artwork can appear on the Dock commit.
    readonly property int carouselMs: 11500
    readonly property int shelfDwellMs: 350
    readonly property int longPressMs: 395
    readonly property int repeatMs: 150

    // ---- State ----
    property var apps: []
    property var appById: ({})
    property var candidates: []
    property var installed: null
    property int rev: 0                 // bumped whenever apps / TMDB items change (bindings read it)
    property int selected: 0
    // Programmatic focus restoration and background inventory updates stay silent.
    property int tileFocusStep: 0
    property url soundDirectory: Cat.dataUrl('custom/sounds')
    property string mode: 'home'        // home | grid | shelf
    property int shelfApp: 0
    property int page: 0
    property int card: 0
    property int pill: 0
    property bool visualEdit: false
    // Freeze the displayed page until a grabbed tile takes a Dock slot.
    property var dragScene: null
    readonly property bool editing: !!dragScene
    property string style: 'none'       // none | carousel | row (what the Top Shelf shows now)
    property var tmdbItems: ({})
    property var shelfOverrides: ({})
    property string badgeRoot: onTv ? Cat.dataUrl('custom/media-badges/') : ''
    property string revealedId: ''
    property bool tmdbAsked: false
    property bool cacheFresh: false
    property var prefs: ({})
    property var shownScene: null
    property bool pointerLive: false
    property bool pointerEnabled: true   // Magic Remote hover (off in scripted previews)
    property double pointerLockUntil: 0
    property Item activeFolder: null
    property string renameAfterMenu: ''
    readonly property QtObject folderGrid: activeFolder || closedFolder
    QtObject { id: closedFolder; property bool shown: false; readonly property bool blocking: false }

    NavigationFeedback {
        id: navigationFeedback
        directory: home.soundDirectory
        clicksEnabled: home.prefs.navigationClicks !== false
        foreground: !!home.Window.window && home.Window.window.active
        readonly property bool inFolder: home.folderGrid.shown
        readonly property bool onWall: home.mode === 'shelf' && home.style === 'row'
        focusX: {
            if (confirmDialog.prepared) return confirmDialog.singleButton ? 0.5 : (confirmDialog.choice ? 0.58 : 0.42);
            if (folderMenu.shown) return (folderMenu.x + folderMenu.width / 2) / home.width;
            if (appMenu.shown) return (appMenu.x + appMenu.width / 2) / home.width;
            if (settings.open) return 0.69;
            if (inFolder) {
                var tile = home.folderGrid.tileAt(home.folderGrid.selected);
                return tile ? tile.mapToItem(home, tile.width / 2, 0).x / home.width : 0.5;
            }
            if (home.carouselFull) return 0.15;
            if (onWall) {
                var face = faces.itemAt(shelfFaces.current);
                return face && home.card > face.firstVisibleCard ? 0.74 : 0.27;
            }
            return (home.marginX + (home.selected % home.cols) * (home.tileW + home.gap) + home.tileW / 2) / home.width;
        }
        route: {
            if (home.renameAfterMenu || (inFolder && home.folderGrid.editNameOnOpen)) return '/folder/input';
            var path = inFolder ? '/folder' : home.carouselFull ? '/film/' + home.page + (home.filmDetails ? '/details' : '') : '';
            if (settings.open) path = '/settings/' + settings.stack.map(function (level) { return level.page; }).join('/');
            if (nameDialog.visible) return path + '/input';
            if (confirmDialog.prepared) return path + '/confirm';
            return path;
        }
        menuDepth: folderMenu.shown ? 2 : appMenu.shown ? 1 : 0
        selection: {
            if (nameDialog.visible) return '';
            if (confirmDialog.prepared) return 'button' + confirmDialog.choice;
            if (folderMenu.shown) return 'row' + folderMenu.index;
            if (appMenu.shown) return 'row' + appMenu.index;
            if (settings.open) return 'row' + settingsView.index;
            if (inFolder) return 'member' + home.folderGrid.selected;
            if (home.carouselFull) return 'button' + home.pill;
            if (onWall) return 'poster' + home.card;
            return 'tile' + home.tileFocusStep;
        }
        focusCue: {
            if (nameDialog.visible) return '';
            if (confirmDialog.prepared || appMenu.shown || settings.open || home.carouselFull ||
                (inFolder && home.folderGrid.selected < 0)) return 'focus_change_small';
            return onWall ? 'focus_change_large' : 'focus_change_app_icon';
        }
    }

    readonly property int focusIndex: {
        if (folderGrid.blocking && apps[selected] && apps[selected].id === folderGrid.folderId) return selected;
        return mode === 'shelf' || restoringMenuFocus || confirmDialog.active ||
               (apps[selected] && fadingRemovals[apps[selected].id]) ? -1 : selected;
    }
    property bool returningToDock: false
    // Below two scene pixels the drawer is visually seated at 1080p.
    readonly property bool dockSeated: Math.abs(dockShift) <= 2
    readonly property bool grid: mode === 'grid'
    readonly property bool carouselFull: mode === 'shelf' && style === 'carousel'
    property bool filmDetails: false
    readonly property bool filmTurning: backdrop.turning
    property real filmDetailOpacity: filmDetails ? 1 : 0
    Behavior on filmDetailOpacity { NumberAnimation { duration: 230; easing.type: Easing.OutQuad } }
    onCarouselFullChanged: {
        if (carouselFull) pagerIdle.arm();
        else { filmDetails = false; pagerIdle.stop(); }
    }
    Timer {
        id: pagerIdle
        repeat: true
        property double deadline: 0
        function arm() { deadline = Date.now() + 5000; interval = 5000; restart(); }
        onTriggered: {
            var remaining = deadline - Date.now();
            if (remaining > 0 && remaining <= 5000) interval = Math.max(1, remaining);
            else stop();
        }
    }
    readonly property int deep: grid && row(selected) >= 3 ? (row(selected) - 2) * rowPitch : 0
    property real gridProgress: 0
    readonly property real gridFrost: Motion.drawerFrostAt(gridProgress)
    readonly property real gridShade: Motion.drawerShadeAt(gridProgress)
    onGridChanged: drawerTravel.retarget(grid ? 1 : 0)
    Timer {
        id: drawerTravel
        interval: 1; repeat: true
        property real from: 0
        property real to: 0
        property double started: 0
        property real duration: 1
        function retarget(target) {
            from = home.gridProgress;
            to = target;
            started = Date.now();
            duration = Math.max(1, Motion.drawer.duration * Math.abs(to - from));
            if (from === to) stop(); else restart();
        }
        onTriggered: {
            var elapsed = Date.now() - started;
            var fraction = elapsed < 0 ? 1 : elapsed / duration;
            home.gridProgress = fraction >= 1 ? to : from + (to - from) * Motion.progressAt(Motion.drawer, fraction);
            if (fraction >= 1) stop();
        }
    }
    property real scrollDepth: deep
    property real shelfShift: carouselFull ? 440 : 0
    Behavior on scrollDepth { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
    Behavior on shelfShift { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
    readonly property real dockShift: -723 * gridProgress - scrollDepth + shelfShift
    readonly property real gridShift: -694 * gridProgress - scrollDepth + shelfShift
    readonly property string interactiveShelf: selected === shelfApp && row(selected) === 0 && shownScene &&
        apps[selected] && shownScene.appId === apps[selected].id && shownScene.item && shownScene.style === style ? style : 'none'
    readonly property bool statusShown: (mode === 'home' || (mode === 'shelf' && style === 'row')) &&
        !editing && !menuApp && !restoringMenuFocus && !settings.open && !folderGrid.blocking && !confirmDialog.active

    function row(i) { return Math.floor(i / cols); }

    property string tvRegion: 'US'
    property string tvLanguage: Qt.locale().name.replace('_', '-')
    Binding { target: Ui; property: "region"; value: Regions.code(home.prefs.tmdbRegion) || Messages.chineseRegion(home.tvLanguage, home.tvRegion) }
    Binding { target: Ui; property: "language"; value: Messages.resolve(home.prefs.uiLanguage, home.tvLanguage) }
    Connections {
        target: Ui
        onLanguageChanged: {
            clock.update();
            if (settings.open) home.refreshSettings();
        }
    }
    property string tvTimeFormat: 'HH12'
    property string tmdbContext: ''
    property int tmdbRequest: 0
    function regionLabel(code) {
        return code === 'auto' ? Ui.text('Automatic (%1)', Regions.name(Regions.code(tvRegion) || 'US', Ui.language)) : Regions.name(code, Ui.language);
    }
    function localeOptions() { return Locale.options(prefs, tvRegion, tvLanguage); }
    function readTvLocale() {
        if (!onTv) return;
        call('luna://com.webos.settingsservice/getSystemSettings',
             { category: 'option', keys: ['smartServiceCountryCode2', 'country'] }, function (r) {
            var value = r && r.settings;
            if (value) tvRegion = Regions.code(value.smartServiceCountryCode2) || Regions.code(value.country) || tvRegion;
            localeTimer.restart();
        });
        call('luna://com.webos.settingsservice/getSystemSettings', { keys: ['localeInfo'] }, function (r) {
            var info = r && r.settings && r.settings.localeInfo;
            if (info && info.locales && info.locales.UI) tvLanguage = String(info.locales.UI).replace(/_/g, '-');
            localeTimer.restart();
        });
        call('luna://com.webos.service.systemservice/getPreferences', { keys: ['timeFormat'] }, function (r) {
            if (r && (r.timeFormat === 'HH12' || r.timeFormat === 'HH24')) tvTimeFormat = r.timeFormat;
            clock.update();
            if (settings.open) refreshSettings();
        });
    }
    function applyLocale() {
        var context = Locale.context(localeOptions());
        if (context !== tmdbContext) {
            tmdbContext = context;
            tmdbRequest++; // Discard replies still in flight for the previous locale.
            tmdbItems = {};
            tmdbAsked = false;
            cacheFresh = loadCache();
            rev++;
            render(true);
            armReveal();
        }
        if (settings.open) refreshSettings();
    }
    Timer { id: localeTimer; interval: 250; onTriggered: home.applyLocale() }
    Timer { interval: 60000; running: home.onTv; repeat: true; onTriggered: home.readTvLocale() }

    function formatClock(date) {
        var hours = date.getHours(), minutes = date.getMinutes();
        var time = (Locale.use12Hour(prefs, tvTimeFormat) ? (hours % 12 || 12) : (hours < 10 ? '0' : '') + hours) +
            ':' + (minutes < 10 ? '0' : '') + minutes;
        if (!Locale.use12Hour(prefs, tvTimeFormat)) return time;
        return Ui.text(hours < 12 ? '%1 AM' : '%1 PM', time);
    }

    // ---- webOS ----
    function call(uri, payload, done) {
        if (luna) luna.call(uri, payload || {}, done || function () {});
        else if (done) done({ returnValue: false, errorText: 'webOS connection unavailable' });
    }

    function toast(message) {
        toastText.text = message;
        toastBox.shown = true;
        toastTimer.restart();
    }

    function serviceErrorDetail(result) {
        var reason = String(result && result.errorText || '');
        if (/permission|not permitted|\bdenied\b|not allowed|unauthori[sz]ed/i.test(reason))
            return Ui.text('The TV didn’t allow this action.');
        if (/not supported|unsupported/i.test(reason)) return Ui.text('This TV doesn’t support this action.');
        if (/timed?\s*out|no response/i.test(reason)) return Ui.text('The TV didn’t respond.');
        if (/service registration failed|connection unavailable|service.*(?:not running|unavailable|does not exist|not found)/i.test(reason))
            return Ui.text('Can’t connect to the TV service.');
        if (/not installed|app.*(?:not found|does not exist|doesn.t exist)|no such app|cannot find (?:the )?app/i.test(reason))
            return Ui.text('This app isn’t installed.');
        return '';
    }
    function reportFailure(title, result, earlierResult) {
        confirmDialog.alert(title, serviceErrorDetail(result) || serviceErrorDetail(earlierResult) || Ui.text('Unknown error.'));
    }
    function launchTarget(name, payload, earlierResult) {
        call('luna://com.webos.applicationManager/launch', payload, function (r) {
            if (!r || r.returnValue !== true) reportFailure(Ui.text('Unable to Open “%1”', name), r, earlierResult);
            else if (payload.id === 'com.palm.app.settings' || payload.id === 'com.webos.app.quicksettings')
                navigationFeedback.settingsStep(true);
        });
    }
    function openTvSettings() {
        launchTarget(Ui.text('System Settings'), { id: 'com.palm.app.settings', params: { target: 'general' } });
    }

    function openFolder(editName) {
        var tile = tileAt(selected);
        if (tile && tile.folderView) {
            activeFolder = tile.folderView;
            activeFolder.open(editName);
        }
    }
    function openFolderForRenameWhenReady() {
        if (!renameAfterMenu || appMenu.shown || appMenu.reveal > 0.22) return;
        var folderId = renameAfterMenu;
        renameAfterMenu = '';
        if (apps[selected] && apps[selected].id === folderId) openFolder(true);
    }
    function launch(app) {
        if (app.folder) {
            openFolder(false);
            return;
        }
        if (app.id === Cat.SETTINGS_ID) {
            if (!onTv || prefs.settingsDestination === 'Launcher Settings') openSettings();
            else if (prefs.settingsDestination === 'Quick Settings') {
                launchTarget(Ui.text('Quick Settings'), { id: 'com.webos.app.quicksettings' });
            } else openTvSettings();
            return;
        }
        if (app.id !== Cat.ESCAPE_ID) Store.set('lastApp', app.id);
        if (app.open) {
            call(app.open, {}, function (r) {
                if (!r || r.returnValue !== true) launchTarget(Ui.appName(app), { id: app.id }, r);
            });
            return;
        }
        launchTarget(Ui.appName(app), { id: app.id });
    }

    function restartIntoLgHome() {
        var name = Ui.text('System Home');
        if (!asHome) { launchTarget(name, { id: Cat.ESCAPE_ID }); return; }
        confirmDialog.prepare(Ui.text('Restart into the system Home Screen?'),
                              Ui.text('The TV will restart into the system Home Screen. The next restart returns to ATLauncher.'),
                              Ui.text('Restart'), 'primary', function () {
            call('luna://com.webos.settingsservice/setSystemSettings',
                 { app_id: Cat.OWN_ID, category: 'atlauncher', settings: { lgHome: String(Date.now()) } }, function (r) {
                if (r && r.returnValue === true) launchTarget(name, { id: Cat.OWN_ID });
                else reportFailure(Ui.text('Unable to Open “%1”', name), r);
            });
        });
        confirmDialog.present(false);
    }

    function returnToPriorViewing() {
        var prev = Store.get('lastApp', '');
        var app = apps.filter(function (a) { return a.id === prev && a.id !== Cat.ESCAPE_ID; })[0];
        if (app) launch(app);
    }

    // ---- TMDB ----
    /* Each user brings their own TMDB API key (free, themoviedb.org/settings/api): Cat.DATA_DIR/tmdb.key on the TV,
       or tmdb.key next to preview.qml on a computer. Without one the Top Shelf shows the apps' own splashes. */
    property string tmdbKey: ''
    readonly property string tmdbNotice: Ui.text('This product uses the TMDB API but is not endorsed or certified by TMDB.')
    function loadTmdbKey() {
        [onTv ? 'file://' + Cat.DATA_DIR + '/tmdb.key' : Qt.resolvedUrl('tmdb.key')].forEach(function (url) {
            var xhr = new XMLHttpRequest();
            xhr.onreadystatechange = function () {
                if (xhr.readyState !== XMLHttpRequest.DONE) return;
                var key = (xhr.responseText || '').replace(/[^0-9a-fA-F]/g, '');
                if (key.length >= 16) tmdbKey = key;
            };
            xhr.open('GET', url);
            try { xhr.send(); } catch (e) {}
        });
    }
    function loadCache() {
        var cache = Store.get('tmdb', null), options = localeOptions();
        if (!cache || !cache.items) return false;
        var parts = String(cache.context || '').split('|');
        if (parts.length !== 3 || parts[0] !== options.region || parts[1] !== options.language ||
            !/^(10|[1-9])$/.test(parts[2])) return false;
        var items = {};
        Object.keys(cache.items).forEach(function (id) {
            items[id] = cache.items[id].slice(0, options.posterNumber);
            items[id].forEach(function (it) { if (it.logo) it.logo = Tmdb.pngLogo(it.logo); });
        });
        tmdbItems = items;
        // Serve available artwork immediately while a larger or newer catalogue is fetched.
        return Number(parts[2]) >= options.posterNumber && Date.now() - cache.ts < Tmdb.TTL;
    }
    function refreshTmdb() {
        if (!tmdbKey) return;
        var options = localeOptions(), context = Locale.context(options), request = ++tmdbRequest;
        Tmdb.refresh(tmdbKey, Cat.tmdbApps(candidates), function (fresh, unavailable) {
            if (!fresh || request !== tmdbRequest || context !== Locale.context(localeOptions())) return;
            // A partial network failure must not evict another provider's usable posters.
            (unavailable || []).forEach(function (id) {
                if (!fresh[id] && tmdbItems[id]) fresh[id] = tmdbItems[id];
            });
            tmdbItems = fresh;
            Store.set('tmdb', { ts: Date.now(), context: context, items: fresh });
            rev++;
            render(true);
        }, options);
    }

    function tmdbStyle(i) {
        var app = apps[i];
        return !prefs.tmdbOff && app && app.style && itemsOf(i).length ? app.style : 'none';
    }
    function styleOf(i) { return apps[i] && apps[i].id === revealedId ? tmdbStyle(i) : 'none'; }
    function itemsOf(i) {
        var app = apps[i];
        return app && (shelfOverrides[app.id] || tmdbItems[app.id]) || [];
    }

    function firstPicture(index) {
        var items = itemsOf(index);
        if (!items.length || !apps[index] || prefs.tmdbOff) return '';
        return apps[index].style === 'row' ? items[0].card : items[0].backdrop;
    }
    function pictureReady(index) {
        var warm = firstPictures.itemAt(index < cols ? index : cols);
        return warm && warm.appIndex === index && warm.status === Image.Ready &&
               String(warm.source) === String(firstPicture(index));
    }
    function wallTexture(slot, index, url) {
        if (!url || index > 2) return null;
        var group = slot >= 0 ? slot : cols;
        var picture = index === 0 ? firstPictures.itemAt(group) : wallPictures.itemAt(2 * group + index - 1);
        return picture && picture.status === Image.Ready && String(picture.source) === String(url) ? picture : null;
    }
    function armReveal() {
        revealTimer.stop();
        var app = apps[shelfApp];
        revealedId = app && pictureReady(shelfApp) ? app.id : '';
        if (app && app.tmdb && !prefs.tmdbOff) {
            revealTimer.index = shelfApp;
            revealTimer.restart();
        }
    }
    function showReadyPicture(index) {
        if (index < 0 || index !== shelfApp || selected !== index || !pictureReady(index)) return;
        var id = apps[index].id;
        if (revealedId !== id) { revealedId = id; render(true); }
    }
    function reveal(index) {
        if (index !== shelfApp || !apps[index] || prefs.tmdbOff) return;
        if (!tmdbAsked && tmdbKey) { tmdbAsked = true; if (!cacheFresh) refreshTmdb(); }
        showReadyPicture(index);
    }
    onTmdbKeyChanged: if (tmdbKey && apps[shelfApp] && apps[shelfApp].tmdb && !revealTimer.running) reveal(shelfApp)

    // Without TMDB: your custom art, else the app's own splash, else its colours (resolved by Catalog.withArt).
    property var layerCatalog: ({})
    property int iconResourceRevision: 0
    property int shelfDirection: 0
    function readLayerCatalog(done) {
        if (!onTv || !watchInventory) return;  // The preview supplies its merged catalog with the inventory.
        var revision = iconResourceRevision;
        var request = new XMLHttpRequest();
        request.onreadystatechange = function () {
            if (request.readyState !== XMLHttpRequest.DONE || revision !== iconResourceRevision) return;
            // A custom layer catalog is optional. Bundled icons also work without one.
            if (request.responseText) {
                try { layerCatalog = JSON.parse(request.responseText); }
                catch (e) { if (done) done(false); return; }
                updateApps();
                if (settings.open) refreshSettings();
            }
            if (done) done(true);
        };
        request.open('GET', Cat.dataUrl('custom/layers/index.json'));
        try { request.send(); } catch (e) { if (done) done(false); }
    }
    function staticItem(app) {
        var shelf = app.shelf || ['#3a3c46', '#0b0c0f'];
        return typeof shelf === 'string' ? { key: shelf, src: shelf } : { key: 'g:' + shelf.join(','), gradient: shelf };
    }

    function sceneFor(index, forDrag) {
        var app = apps[index], st = forDrag ? tmdbStyle(index) : styleOf(index), items = itemsOf(index);
        var item = st === 'carousel' ? items[page % items.length] : st === 'row' ? items[Math.min(card, items.length - 1)] : null;
        var result = { appId: app.id, slot: index < cols ? index : -1, horizontal: shelfDirection !== 0, direction: shelfDirection,
                       item: item, style: st };
        if (item) {
            result.src = st === 'row' ? item.card : item.backdrop;
            result.key = app.id + '|' + st + '|' + result.src;
            if (st === 'row') result.items = items;
            else {
                result.logo = item.logo;
                result.pageIndex = page % items.length;
            }
        } else if (app.shelfIcon) {
            result.key = app.id + '|icon|' + app.shelfIcon + '|' + app.color;
            result.shelfIcon = app.shelfIcon;
            result.iconColor = app.color;
        } else if (app.brand && (forDrag || (index < cols && mode !== 'grid')) && !app.customShelf) {
            result.key = 'brand|' + app.id;
            result.mark = app.brand.mark;
            result.flatMark = !!app.brand.flatMark;
            result.darkSettingsShelf = app.id === Cat.SETTINGS_ID;
            result.gradient = app.brand.colors;
        } else {
            var art = staticItem(app);
            result.key = app.id + '|' + art.key;
            result.src = art.src;
            result.gradient = art.gradient;
        }
        return result;
    }

    // ---- Modes and layout ----
    function setMode(next) {
        if (next !== mode) pointerLockUntil = Date.now() + 480;
        mode = next;
    }

    // Apply the derived state: the Top Shelf style, the scene, the carousel timer.
    function render(fresh, turn) {
        style = editing ? dragScene.style : styleOf(shelfApp);
        if (style === 'none' && mode === 'shelf') setMode('home');
        if (fresh) rev++;
        scheduleCarousel();
        if (editing) { backdrop.show(dragScene); return; }
        if ((grid || returningToDock) && shownScene) return;
        if (apps[shelfApp] && (shelfApp === selected || mode === 'shelf')) {
            var scene = sceneFor(shelfApp);
            scene.turn = turn || null;
            backdrop.show(scene);
        }
    }

    function turnPage(step, automatic) {
        if (!automatic) {
            if (!backdrop.acceptsManualPage()) return;
            pagerIdle.arm();
        }
        var count = itemsOf(shelfApp).length;
        if (count < 2) return;
        var target = page % count + step;
        if (!automatic && (target < 0 || target >= count)) return;
        var next = (target + count) % count;
        var wrap = automatic && next === 0;
        var bridge = wrap && count > 2 && rewindPicture.status === Image.Ready &&
                     String(rewindPicture.source) === itemsOf(shelfApp)[1].backdrop;
        page = bridge ? 1 : next;
        pill = 0;
        render(false, { direction: wrap ? -1 : step, automatic: automatic, wrap: wrap, bridge: bridge });
    }

    function scheduleCarousel() {
        var items = itemsOf(shelfApp);
        if (editing || returningToDock || settings.open || shelfApp !== selected || mode !== 'home' || styleOf(shelfApp) !== 'carousel' ||
            items.length < 2) { carouselTimer.stop(); return; }
        var url = items[page % items.length].backdrop;
        var appId = apps[shelfApp].id;
        var ready = !!shownScene && shownScene.appId === appId && shownScene.style === 'carousel' && shownScene.src === url;
        // Start a full hold when the artwork appears. A failed download still yields to the next page.
        var key = JSON.stringify([appId, page, url, ready, mode, pill]);
        if (carouselTimer.running && carouselTimer.heldPage === key) return;
        carouselTimer.heldPage = key;
        carouselTimer.deadline = Date.now() + carouselMs;
        carouselTimer.interval = Math.min(500, carouselMs);
        carouselTimer.restart();
    }

    function followFocus() {
        if (grid) { returningToDock = false; shelfTimer.stop(); revealTimer.stop(); return; }
        if (returningToDock) {
            shelfTimer.stop();
            if (dockSeated) dockDwell.seatedAt = Date.now();
            return;
        }
        if (selected !== shelfApp) shelfTimer.restart();
        else { shelfTimer.stop(); showReadyPicture(selected); }
    }

    function tileAt(i) { return tileRepeater.itemAt(i); }

    function move(dx, dy) {
        var col = selected % cols, next = selected;
        if (dx) {
            if (col + dx < 0 || col + dx >= cols || selected + dx >= apps.length) return;
            next = selected + dx;
        } else {
            var r = row(selected) + dy, lastRow = row(apps.length - 1);
            if (r < 0 || r > lastRow) return;
            next = Math.min(r * cols + col, apps.length - 1);
            while (next > r * cols && apps[next].gap) next--;
        }
        if (apps[next].gap) return;
        focusTile(next, dx, dy);
    }

    function focusTile(index, dx, dy) {
        if (index === selected && mode !== 'shelf') return;
        tileFocusStep++;
        shelfDirection = !dy && row(selected) === 0 && row(index) === 0 ?
                    (index > selected ? 1 : index < selected ? -1 : 0) : 0;
        var oldMode = mode;
        backdrop.discardPending();
        selected = index;
        if (oldMode === 'grid' && row(selected) === 0) returningToDock = true;
        setMode(row(selected) > 0 ? 'grid' : 'home');
        if (oldMode !== mode || selected === shelfApp) render();
        else carouselTimer.stop();
        followFocus();
    }

    function press() {
        var app = mode === 'shelf' ? apps[shelfApp] : apps[selected];
        if (!app || app.gap) return;
        if (app.folder && mode !== 'shelf') {
            pressTarget = '';
            launch(app);
            return;
        }
        if (mode === 'shelf' && style === 'carousel' && (!shownScene || shownScene.appId !== app.id || !shownScene.item)) return;
        if (carouselFull) {
            if (filmTurning) return;
            pagerIdle.arm();
            if (!filmDetails) { filmDetails = true; pill = 0; return; }
        }
        pressTarget = mode === 'shelf' ? (style === 'row' ? 'card' : (pill === 0 ? 'play' : 'info')) : 'tile';
        pressTimer.app = app;
        pressTimer.restart();
    }
    property string pressTarget: ''
    Timer {
        id: pressTimer
        interval: 110
        property var app: null
        onTriggered: { home.pressTarget = ''; home.launch(app); }
    }

    function gridKey(key) {
        if (key === Qt.Key_Left) move(-1, 0);
        else if (key === Qt.Key_Right) move(1, 0);
        else if (key === Qt.Key_Down) move(0, 1);
        else if (key === Qt.Key_Up) {
            if (row(selected) > 0) move(0, -1);
            else enterShelf();
        } else return false;
        return true;
    }

    function commitShelf() {
        returningToDock = false;
        shelfTimer.stop();
        shelfApp = selected;
        page = 0; card = 0;
        armReveal();
        render();
    }
    function enterShelf() {
        if (shelfApp !== selected) commitShelf();
        if (interactiveShelf !== 'row' && interactiveShelf !== 'carousel') return;
        pill = 0;
        setMode('shelf');
        render();
    }

    function shelfKey(key, back) {
        var n = itemsOf(shelfApp).length;
        if (styleOf(shelfApp) === 'carousel') {
            if (key === Qt.Key_Left || key === Qt.Key_Right) {
                turnPage(key === Qt.Key_Left ? -1 : 1, false);
            } else if (filmDetails && back) {
                filmDetails = false; pill = 0; pagerIdle.arm();
            } else if (filmDetails && (key === Qt.Key_Up || key === Qt.Key_Down)) {
                if (filmTurning) return true;
                pill = key === Qt.Key_Up ? 0 : 1; pagerIdle.arm();
            } else if (key === Qt.Key_Down || back) {
                setMode('home'); render();
            } else if (key === Qt.Key_Up) pagerIdle.arm();
            else return false;
            return true;
        }
        if (key === Qt.Key_Down || back) { setMode('home'); pill = 0; render(); return true; }
        if (key === Qt.Key_Left) {
            if (card > 0) { card--; render(); }
        } else if (key === Qt.Key_Right) {
            if (card < n - 1) { card++; render(); }
        } else if (key !== Qt.Key_Up) return false;
        return true;
    }

    // ---- App list ----
    property var sources: []
    function readSources() {
        if (!onTv) return;
        call('luna://com.webos.service.eim/getAllInputStatus', {}, function (r) {
            if (!r || !r.returnValue || !Array.isArray(r.devices)) return;
            var next = [];
            r.devices.forEach(function (d) {
                if (d.appId) next.push({ id: d.appId, label: d.label || d.id, port: d.id, connected: d.connected === true });
            });
            if (JSON.stringify(next) === JSON.stringify(sources)) return;
            sources = next;
            Store.set('inputInventory', next);
            updateApps();
            if (settings.open) refreshSettings();
        });
    }
    Timer { interval: 3000; repeat: true; running: home.onTv; onTriggered: home.readSources() }
    function sourcePref(id) { return (prefs.sources || {})[id] || {}; }
    function visibilityLabel(shown) { return Ui.text(shown ? 'Shown' : 'Hidden'); }
    function sourceVisibilityLabel(mode) {
        if (mode === 'On' || mode === 'Off') return visibilityLabel(mode === 'On');
        return Ui.text('Automatic');
    }
    function changeSource(id, key, value) {
        var next = JSON.parse(JSON.stringify(prefs.sources || {}));
        if (!next[id]) next[id] = {};
        next[id][key] = value;
        setPref('sources', next);
        updateApps();
        refreshSettings();
    }
    function storeState() {
        return { order: Store.get('order', null), seen: Store.get('seen', null), hidden: Store.get('hidden', []) };
    }
    function saveOrder() { Store.set('order', apps.filter(Cat.movable).map(function (a) { return a.id; })); }
    function isHidden(id) { return Cat.isHidden(id, storeState()); }
    function setHidden(id, hide) {
        var hidden = Store.get('hidden', []).filter(function (h) { return h !== id; }), seen = Store.get('seen', {}) || {};
        if (hide) hidden.push(id);
        else if (seen[id] === 'hidden') { seen[id] = 'shown'; Store.set('seen', seen); }
        Store.set('hidden', hidden);
    }

    function updateApps(animateLayout) {
        if (animateLayout) layoutSettle.restart();
        if (pendingMove && moveExit.running) return;
        var focusId = apps[selected] && apps[selected].id, shelfId = apps[shelfApp] && apps[shelfApp].id;
        var st = storeState();
        var hadSeen = !!st.seen;
        var r = Cat.arrange(installed, st, [appId, Cat.OWN_ID], { storeIcons: prefs.storeIcons !== false, storeOff: prefs.storeOff || [],
            iconRevision: iconResourceRevision,
            sources: sources, sourcePrefs: prefs.sources, folders: prefs.folders, layers: prefs.layeredArtwork === false ? null : layerCatalog });
        if (installed && (st.seen || hadSeen)) Store.set('seen', st.seen);
        apps = r.apps;
        candidates = r.candidates;
        var byId = {};
        apps.forEach(function (a) { byId[a.id] = a; });
        appById = byId;
        var saved = Store.get('order', []) || [];
        if (installed) {
            var visibleIds = apps.map(function (a) { return a.id; });
            var missingInputs = sources.filter(function (d) { return visibleIds.indexOf(d.id) < 0; });
            var order = saved.filter(function (id) {
                return !missingInputs.some(function (d) { return d.id === id; });
            });
            visibleIds.forEach(function (id) { if (order.indexOf(id) < 0) order.push(id); });
            if (JSON.stringify(saved) !== JSON.stringify(order)) Store.set('order', order);
        }
        var ids = apps.map(function (a) { return a.id; });
        Cat.syncAppModel(appModel, ids);
        if (editing && ids.indexOf(focusId) < 0) dragScene = null;
        var last = Math.max(0, apps.length - 1);
        selected = ids.indexOf(focusId) >= 0 ? ids.indexOf(focusId) : Math.min(selected, last);
        shelfApp = ids.indexOf(shelfId) >= 0 ? ids.indexOf(shelfId) : Math.min(shelfApp, last);
        if (mode !== 'shelf') mode = row(selected) > 0 ? 'grid' : 'home';
        render(true);
    }

    // The installed-app list: tools/apps-watch.sh (root, started at boot) follows SAM's list and writes it as
    // apps.json into Cat.DATA_DIR; read it here every 10 s (parsed only when it changed).
    property bool watchInventory: onTv
    property int inventoryRead: 0
    property string appsText: ''
    function readApps() {
        if (!watchInventory) return;
        var sequence = ++inventoryRead;
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE || sequence !== inventoryRead) return;
            var text = xhr.responseText;
            if (!text || text === appsText) return;
            var r;
            try { r = JSON.parse(text); } catch (e) { return; }
            if (!r || !r.apps) return;
            var map = {};
            r.apps.forEach(function (a) { map[a.id] = a; });
            appsText = text;
            receiveInventory(map);
            if (settings.open) refreshSettings();
        };
        xhr.open('GET', 'file://' + Cat.DATA_DIR + '/apps.json');
        try { xhr.send(); } catch (e) {}
    }
    Timer { interval: 10000; repeat: true; running: home.watchInventory; onTriggered: home.readApps() }

    // ---- Edit mode (hold OK on an icon) ----
    Timer {
        id: editIdle
        interval: 30000
        running: home.editing || home.visualEdit
        onTriggered: {
            if (home.editing) home.finishEditing();
            home.visualEdit = false;
            home.render();
        }
    }
    function touchEditTimer() { if (editing || visualEdit) editIdle.restart(); }
    function startVisualEdit() {
        if (editing) finishEditing();
        closeSettings(true);
        visualEdit = true;
        pressTimer.stop(); holdTimer.stop(); pressTarget = '';
        setMode('grid');
        render();
    }
    function chooseEditApp(index) {
        if (!Cat.movable(apps[index])) return;
        selected = index;
        startEditing();
    }
    function placeEditApp(index) {
        if (!Cat.movable(apps[index])) return;
        moveGrabbedApp(index);
        finishEditing();
    }
    function moveGrabbedApp(index) {
        var from = selected, entersDock = row(from) > 0 && row(index) === 0;
        if (from !== index) tileFocusStep++;
        var shelfId = apps[shelfApp].id;
        var list = apps.slice();
        list.splice(index, 0, list.splice(from, 1)[0]);
        apps = list;
        appModel.move(from, index, 1);
        selected = index;
        shelfApp = list.map(function (entry) { return entry.id; }).indexOf(shelfId);
        setMode(row(index) > 0 ? 'grid' : 'home');
        if (entersDock && dragScene.appId !== apps[index].id) {
            shelfDirection = 0;
            shelfApp = index;
            page = 0; card = 0;
            armReveal();
            dragScene = sceneFor(index, true);
        }
        if (revealTimer.running) revealTimer.index = shelfApp;
        render();
    }
    function startEditing() {
        var app = apps[selected];
        if (!Cat.movable(app)) return;
        returningToDock = false;
        shelfTimer.stop();
        backdrop.discardPending();
        dragScene = shownScene || sceneFor(shelfApp, true);
        render(true);
    }
    function finishEditing() {
        dragScene = null;
        saveOrder();
        if (row(selected) === 0 && shelfApp !== selected) commitShelf();
        else render();
    }
    function editKey(key, back) {
        if (back) { finishEditing(); return true; }
        var col = selected % cols, to = -1;
        if (key === Qt.Key_Left) { if (col > 0) to = selected - 1; }
        else if (key === Qt.Key_Right) { if (col < cols - 1 && selected + 1 < apps.length) to = selected + 1; }
        else if (key === Qt.Key_Up) { if (selected >= cols) to = selected - cols; }
        else if (key === Qt.Key_Down) { if (row(selected) < row(apps.length - 1)) to = Math.min(selected + cols, apps.length - 1); }
        else return false;
        if (to >= 0 && !Cat.movable(apps[to])) to = -1;
        if (to < 0) return true;
        moveGrabbedApp(to);
        saveOrder();
        return true;
    }

    // ---- Settings ----
    function setPref(name, value) { var p = {}; for (var key in prefs) p[key] = prefs[key]; p[name] = value; prefs = p; Store.set('prefs', p); }
    function onOff(on) { return Ui.text(on ? 'On' : 'Off'); }

    function reorderFolderMember(folderId, memberId, targetId) {
        var folders = JSON.parse(JSON.stringify(prefs.folders || []));
        var folder = folders.filter(function (f) { return f.id === folderId; })[0];
        if (!folder) return;
        var from = folder.members.indexOf(memberId), to = folder.members.indexOf(targetId);
        if (from < 0 || to < 0 || from === to) return;
        folder.members.splice(to, 0, folder.members.splice(from, 1)[0]);
        setPref('folders', folders);
        updateApps();
    }
    property var pendingMove: null
    property var arrivingMove: null
    Timer { id: moveExit; interval: FocusMotion.tileExitMs; onTriggered: home.finishFolderMove() }
    Timer { id: layoutSettle; interval: 360; onTriggered: home.arrivingMove = null }
    function moveToFolder(app, target) {
        if (pendingMove) finishFolderMove();
        var list = JSON.parse(JSON.stringify(prefs.folders || []));
        var source = '';
        list.forEach(function (f) { if (f.members.indexOf(app.id) >= 0) source = f.id; });
        if (source === target) return;
        if (target === 'new') {
            target = 'folder:' + Date.now();
            list.push({ id: target, name: Ui.text('Folder'), members: [] });
        } else if (target && !list.some(function (f) { return f.id === target; })) return;
        list.forEach(function (f) {
            f.members = f.members.filter(function (id) { return id !== app.id; });
            if (f.id === target) f.members.push(app.id);
        });
        pendingMove = {id: app.id, source: source, target: target};
        setPref('folders', list.filter(function (f) { return f.members.length; }));
        if (settings.open) finishFolderMove();
        else moveExit.restart();
    }
    function finishFolderMove() {
        var change = pendingMove;
        if (!change) return;
        moveExit.stop();
        arrivingMove = change;
        // Retire the old delegate while it is still transparent.
        updateApps(true);
        pendingMove = null;
        if (folderGrid.shown && change.source === folderGrid.folderId && appById[change.source]) return;
        var focus = apps.map(function (a) { return a.id; }).indexOf(change.target || change.id);
        if (focus >= 0) openAt(focus);
    }
    function renameFolder(folder) {
        nameDialog.edit(folder.name, 64, function (value) {
            var list = JSON.parse(JSON.stringify(prefs.folders || []));
            list.forEach(function (f) { if (f.id === folder.id) f.name = value || f.name || Ui.text('Folder'); });
            setPref('folders', list);
            updateApps();
            if (settings.open) refreshSettings();
        }, settings.open ? Ui.text('Rename Folder') : '');
    }
    function folderPage(id) {
        var folder = appById[id], rows = [];
        if (!folder) return { title: Ui.text('Folder'), rows: rows };
        folder.members.forEach(function (a) {
            rows.push({ label: Ui.appName(a), image: a.tile || a.icon, glyph: 'apps',
                act: function () { closeSettings(true); launch(a); } });
        });
        rows.push({ label: Ui.text('Rename Folder'), glyph: 'pencil', act: function () { renameFolder(folder); } });
        rows.push({ label: Ui.text('Move Apps Out'), glyph: 'move', page: 'ungroup:' + id });
        return { title: folder.name, rows: rows };
    }
    function settingsAppRows(system) {
        var state = storeState();
        return candidates.filter(function (app) { return app.id !== Cat.SETTINGS_ID && !!app.systemEntry === system; }).map(function (app) {
            var name = Ui.appName(app);
            var hidden = !!Cat.isHidden(app.id, state);
            return { label: name, appArtwork: app, page: 'app:' + app.id, value: visibilityLabel(!hidden),
                     hidden: hidden, sortKey: AppNameOrder.key(name) };
        }).sort(function (a, b) {
            return Number(a.hidden) - Number(b.hidden) || a.sortKey.localeCompare(b.sortKey) ||
                   a.label.localeCompare(b.label) || a.page.localeCompare(b.page);
        });
    }
    function pageFor(id) {
        if (id.indexOf('folder:') === 0) return folderPage(id);
        if (id.indexOf('ungroup:') === 0) {
            var folder = appById[id.slice(8)];
            return { title: Ui.text('Move to Home Screen'), rows: (folder ? folder.members : []).map(function (a) {
                return { label: Ui.appName(a), image: a.tile || a.icon, glyph: 'apps',
                    act: function () { closeSettings(true); moveToFolder(a, ''); } };
            }) };
        }
        if (id === 'top') {
            var sections = [
                { label: Ui.text('General'), page: 'preferences' },
                { label: Ui.text('Profiles and Accounts'), page: 'accounts' },
                { label: Ui.text('Video and Audio'), page: 'av' }
            ];
            if (onTv) sections.push({ label: Ui.text('Input Sources'), glyph: 'tv', page: 'sources' });
            sections.push({ label: Ui.text('Apps'), page: 'apps', glyph: 'apps' });
            if (onTv) sections.push({ label: Ui.text('System'), page: 'system', glyph: 'system' });
            return { title: Ui.text('Settings'), rows: sections };
        }
        if (id === 'accounts') return { title: Ui.text('Profiles and Accounts'), rows: [
            { group: Ui.text('Default'), label: Ui.text('Add Default Profile') },
            { group: Ui.text('Other'), label: Ui.text('Add New Profile') }
        ] };
        if (id === 'av') return { title: Ui.text('Video and Audio'), rows: [
            { group: Ui.text('Audio'), label: Ui.text('Navigation Clicks'), value: onOff(prefs.navigationClicks !== false),
              act: function () { setPref('navigationClicks', prefs.navigationClicks === false); refreshSettings(); } },
            { label: Ui.text('Sound Effects and Music'), value: onOff(prefs.soundEffectsAndMusic !== false),
              act: function () { setPref('soundEffectsAndMusic', prefs.soundEffectsAndMusic === false); refreshSettings(); } }
        ] };
        if (id === 'preferences') return { title: Ui.text('General'), rows: [
            { label: Ui.text('About'), page: 'about' },
            { label: Ui.text('Appearance'), value: Ui.text(prefs.appearance || 'Automatic'),
              note: Ui.text('Change the appearance of backgrounds and menus.'),
              choices: ['Automatic', 'Light', 'Dark'], current: prefs.appearance || 'Automatic',
              choiceNote: function () { return Ui.text('Select Light or Dark to change the appearance of backgrounds and menus. Select Automatic to change the appearance to Dark at night, and Light during the day.'); },
              choose: function (v) { setPref('appearance', v); } },
            { group: Ui.text('Language & Region'), label: Ui.text('Language'), value: Ui.localizedLanguageName(Ui.language),
              illustration: 'globe', choices: Messages.languageChoices(Ui.language),
              current: !prefs.uiLanguage || prefs.uiLanguage === 'auto' ? 'auto' : Ui.language,
              format: function (tag) { return Ui.languageName(tag); },
              formatDetail: function (tag) {
                  var translation = Ui.localizedLanguageName(tag === 'auto' ? Messages.resolve('auto', tvLanguage) : tag);
                  return tag === Ui.language || translation === Ui.languageName(tag) ? '' : translation;
              },
              choose: function (tag) { setPref('uiLanguage', tag); applyLocale(); } },
            { label: Ui.text('Region'), value: regionLabel(Regions.code(prefs.tmdbRegion) || 'auto'),
              choices: Regions.choices(Locale.effectiveRegion(prefs, tvRegion), Ui.language),
              current: Regions.code(prefs.tmdbRegion) || 'auto', format: regionLabel,
              choose: function (code) { setPref('tmdbRegion', code); applyLocale(); } },
            { label: Ui.text('Time Format'), value: Locale.use12Hour(prefs, tvTimeFormat) ? Ui.text('12-Hour') : Ui.text('24-Hour'),
              act: function () { setPref('clockMode', Locale.use12Hour(prefs, tvTimeFormat) ? '24' : '12'); clock.update(); refreshSettings(); } },
            { group: Ui.text('Home Screen'), label: Ui.text('Settings App'), value: Ui.text(prefs.settingsDestination || 'System Settings'),
              note: Ui.text('Choose what the Settings app opens.'),
              choices: ['System Settings', 'Quick Settings', 'Launcher Settings'], current: prefs.settingsDestination || 'System Settings',
              choiceNote: function (v) {
                  return v === 'System Settings' || v === 'Quick Settings' ? Ui.text('Press and hold the Settings app to open Launcher Settings.') : '';
              },
              choose: function (v) { setPref('settingsDestination', v); } }
        ] };
        if (id === 'about') return { title: Ui.text('About'), rows: [
            { label: 'ATLauncher', value: version || '', note: (onTv ?
                Ui.text('A Home Screen for this TV, inspired by Apple TV. Not affiliated with LG, Apple or the apps shown.') :
                Ui.text('A Home Screen for this Mac.')) + ' ' + tmdbNotice },
            { label: 'GitHub', value: 'ratelimits/atlauncher', note: 'github.com/ratelimits/atlauncher' }
        ] };
        if (id === 'sources') return { title: Ui.text('Input Sources'), rows: sources.map(function (d) {
            var pref = sourcePref(d.id), name = pref.name || d.label;
            return { label: name, value: sourceVisibilityLabel(pref.mode), page: 'source:' + d.id,
                     glyph: 'tv', note: Ui.text(d.connected ? '“%1” is connected.' : '“%1” is disconnected.', name) };
        }) };
        if (id.indexOf('source:') === 0) {
            var sourceId = id.slice(7), d = sources.filter(function (item) { return item.id === sourceId; })[0];
            if (!d) return { title: Ui.text('Input Sources'), rows: [] };
            var pref = sourcePref(sourceId), mode = pref.mode || 'Automatic';
            return { title: pref.name || d.label, rows: [
                { label: Ui.text('Visibility'), value: sourceVisibilityLabel(mode), glyph: 'tv', note: Ui.text('Automatic shows this input while a device is connected.'),
                  choices: ['Automatic', 'On', 'Off'], current: mode, format: sourceVisibilityLabel,
                  choose: function (v) { changeSource(sourceId, 'mode', v); } },
                { label: Ui.text('Rename'), value: pref.name || d.label, glyph: 'tv', note: Ui.text('Leave blank to use the system name.'),
                  input: { title: Ui.text('Rename Input'), text: pref.name || d.label, limit: 64,
                      save: function (value) { changeSource(sourceId, 'name', value); } } }
            ] };
        }
        if (id === 'lg-apps') return { title: Ui.text('More System Apps'), rows: settingsAppRows(true) };
        if (id === 'apps') {
            var rows = [];
            if (onTv) rows.push({ group: Ui.text('Icon Sources'), label: Ui.text('Update Icon Resources'), glyph: 'apps',
                note: Ui.text('Refresh App Store icons and the project’s built-in icons.'), busy: iconRefresh.busy,
                readOnly: iconRefresh.busy, act: updateIconResources });
            rows.push(
                { group: onTv ? '' : Ui.text('Icon Sources'), label: Ui.text('App Store'), value: onOff(prefs.storeIcons !== false), glyph: 'apps',
                  note: Ui.text('Use icons from the App Store.'),
                  act: function () { setPref('storeIcons', prefs.storeIcons === false); updateApps(); refreshSettings(); } },
                { label: Ui.text('Built-in'), value: onOff(prefs.layeredArtwork !== false), glyph: 'look',
                  note: Ui.text('Use the project’s built-in icons.'),
                  act: function () { setPref('layeredArtwork', prefs.layeredArtwork === false); updateApps(); refreshSettings(); } },
                { group: Ui.text('Top Shelf'), label: Ui.text('Movies and Shows'), value: tmdbKey ? onOff(!prefs.tmdbOff) : Ui.text('No API key'), glyph: 'shelf',
                  act: function () { setPref('tmdbOff', !prefs.tmdbOff); armReveal(); render(true); refreshSettings(); } },
                { label: Ui.text('Poster Number'), value: String(localeOptions().posterNumber), glyph: 'shelf',
                  choices: [1,2,3,4,5,6,7,8,9,10], current: localeOptions().posterNumber,
                  choose: function (v) {
                      setPref('posterNumber', v);
                      page = 0; card = 0; applyLocale();
                  } },
                { label: Ui.text('Swipe Up Hint'), value: Ui.text(shelfHint.full ? 'Full' : 'Arrow'), glyph: 'shelf',
                  choices: ['arrow','full'], current: shelfHint.full ? 'full' : 'arrow',
                  format: function (v) { return Ui.text(v === 'full' ? 'Full' : 'Arrow'); },
                  choose: function (v) { setPref('shelfHint', v); } }
            );
            var appRows = settingsAppRows(false);
            if (appRows.length) appRows[0].group = Ui.text('Applications');
            rows = rows.concat(appRows);
            if (onTv && candidates.some(function (app) { return app.systemEntry; }))
                rows.push({ group: Ui.text('System'), label: Ui.text('More System Apps'), page: 'lg-apps', glyph: 'tv' });
            return { title: Ui.text('Apps'), rows: rows };
        }
        if (id.indexOf('app:') === 0) return appPage(id.slice(4));
        return { title: Ui.text('System'), rows: [
            { label: Ui.text('Open System Settings'), act: openTvSettings },
            { label: Ui.text('Open System Home'), act: restartIntoLgHome,
              note: asHome ? Ui.text('The TV will restart into the system Home Screen. The next restart returns to ATLauncher.') : '' }
        ] };
    }

    property var runningIds: []
    function refreshRunning() {
        call('luna://com.webos.applicationManager/running', {}, function (r) {
            runningIds = ((r && r.running) || []).map(function (a) { return a.id; });
            if (settings.open) refreshSettings();
        });
    }
    property var loadPreviewIcons: null
    function updateIconResources() { iconRefresh.begin(); }
    Timer {
        id: previewIconLoad
        // Give the local preview one worker poll, as on TV, before reading its snapshot.
        interval: iconRefresh.interval
        onTriggered: {
            var token = iconRefresh.requestId;
            var local = home.loadPreviewIcons && home.loadPreviewIcons();
            if (local && local.installed && local.layers) {
                home.layerCatalog = local.layers;
                home.receiveInventory(local.installed);
                iconRefresh.finish(token, 'preview');
            } else iconRefresh.finish(token, 'failed');
        }
    }
    IconRefresh {
        id: iconRefresh
        statusFile: Cat.dataUrl('refetch.status')
        monitorWorker: home.watchInventory
        onBusyChanged: if (settings.open) home.refreshSettings()
        onRequested: {
            ++home.iconResourceRevision;
            if (!monitorWorker) {
                previewIconLoad.start();
                return;
            }
            home.readLayerCatalog(function (ok) {
                if (requestId !== token) return;
                if (!ok) { finish(token, 'failed'); return; }
                home.call('luna://com.webos.settingsservice/setSystemSettings',
                          {app_id: Cat.OWN_ID, category: 'atlauncher', settings: {refetch: token}}, function (r) {
                    if (!r || r.returnValue !== true) finish(token, 'failed', r);
                });
            });
        }
        onCompleted: {
            if (outcome === 'updated' || outcome === 'partial') { home.readApps(); home.updateApps(); }
            if (outcome === 'preview' || outcome === 'updated') {
                confirmDialog.alert(Ui.text('Icon Resources Updated'), outcome === 'preview'
                    ? Ui.text('The icons in this preview have been reloaded.') : Ui.text('Your app icons are up to date.'));
            } else {
                var message = outcome === 'timeout' ? Ui.text('The icon update couldn’t be confirmed.')
                    : outcome === 'partial' ? Ui.text('Some icons couldn’t be updated. Try again later.')
                    : home.serviceErrorDetail(result) || Ui.text('Try again later.');
                confirmDialog.alert(Ui.text('Unable to Update Icons'), message);
            }
        }
    }
    function askQuit(app, afterMenu) {
        confirmDialog.prepare(Ui.text('Quit “%1”?', Ui.appName(app)),
                              Ui.text('Unsaved changes may be lost.'), Ui.text('Quit'), 'destructive',
                              function () { quitApp(app); });
        if (!afterMenu) confirmDialog.present(false);
    }
    function quitApp(app) {
        var name = Ui.appName(app);
        call('luna://com.webos.applicationManager/closeByAppId', { id: app.id }, function (r) {
            if (!r || r.returnValue !== true) reportFailure(Ui.text('Unable to Quit “%1”', name), r);
            if (settings.open) refreshRunning();
        });
    }
    function appPage(id) {
        var app = candidates.filter(function (a) { return a.id === id; })[0];
        if (!app) return { title: Ui.text('Apps'), rows: [] };
        var hidden = isHidden(app.id);
        var rows = [
            { label: Ui.text('Visibility'), value: visibilityLabel(!hidden),
              act: function () { setHidden(app.id, !hidden); updateApps(); refreshSettings(); } },
            { label: Ui.text('Icon Source'), readOnly: true, value: function () { return Ui.text(settingsView.iconSourceFor(id)); } }
        ];
        if (runningIds.indexOf(app.id) >= 0 && !app.builtin) rows.push({ label: Ui.text('Quit App'), note: Ui.text('%1 is running. Press OK to quit it.', Ui.appName(app)),
            act: function () { askQuit(app, false); } });
        if (deletable(app)) rows.push({ label: Ui.text('Delete App'),
            note: Ui.text('Delete “%1” and its data from this TV.', Ui.appName(app)),
            act: function () { askDelete(app, false); } });
        return { title: Ui.appName(app), appArtwork: app, hideNotes: !!app.systemEntry, rows: rows };
    }

    QtObject {
        id: settings
        property bool open: false
        property var stack: []
    }
    function choicePage(owner, order) {
        return { title: owner.label, illustration: owner.illustration, twoLineRows: !!owner.formatDetail, rows: (order || owner.choices).map(function (v) {
            return { label: owner.format ? owner.format(v) : Ui.text(String(v)),
                     note: owner.choiceNote ? owner.choiceNote(v) : '',
                     detail: owner.formatDetail ? owner.formatDetail(v) : '', checked: v === owner.current,
                     pick: function () { owner.choose(v); } };
        }) };
    }
    function refreshSettings(direction) {
        var level = settings.stack[settings.stack.length - 1];
        var pg;
        if (level.parentPage) {
            var owner = pageFor(level.parentPage).rows[level.parentIndex];
            if (!owner || !owner.choices) {
                settings.stack = settings.stack.slice(0, -1);
                refreshSettings(-1);
                return;
            }
            pg = choicePage(owner, level.choiceOrder);
        } else pg = pageFor(level.page);
        if (level.page === 'apps' || level.page === 'lg-apps') {
            var active = settingsView.currentPanel;
            var anchor = level.returnPage || (active.pageId === level.page && active.selection.page);
            if (anchor) {
                var found = pg.rows.map(function (row) { return row.page; }).indexOf(anchor);
                if (found >= 0) level.index = found;
            }
            level.returnPage = '';
        }
        level.index = pg.rows.length ? Math.max(0, Math.min(level.index, pg.rows.length - 1)) : -1;
        if (direction > 0 && settings.stack.length > 1)
            settings.stack[settings.stack.length - 2].scrollOffset = settingsView.currentPanel.scrollDestination;
        settingsView.present(level.page, pg, level.index, direction || 0, level.scrollOffset);
    }
    function openSettings() { openPage('top'); }
    function openPage(id) {
        if (!settings.open) navigationFeedback.settingsStep(true);
        settingsView.reset();
        settings.stack = [{ page: id, index: 0 }];
        settingsFade.animated = true;
        settings.open = true;
        carouselTimer.stop();
        refreshSettings();
    }
    function closeSettings(instant) {
        if (!settings.open) return;
        if (!instant) navigationFeedback.settingsStep(false);
        settingsFade.animated = !instant;
        settings.open = false;
        render();
    }
    function settingsKey(key, back) {
        if (!back && !isOk(key) && key !== Qt.Key_Up && key !== Qt.Key_Down)
            return key === Qt.Key_Left || key === Qt.Key_Right;
        if (settingsView.transitioning) {
            if (!settingsView.pendingKey) settingsView.pendingKey = back ? Qt.Key_Back : key;
            return true;
        }
        var level = settings.stack[settings.stack.length - 1], n = settingsView.page.rows.length;
        if (back) {
            if (settings.stack.length > 1) {
                settings.stack = settings.stack.slice(0, -1);
                refreshSettings(-1);
                navigationFeedback.settingsStep(false);
            } else closeSettings();
        } else if (key === Qt.Key_Up || key === Qt.Key_Down) {
            var to = level.index + (key === Qt.Key_Up ? -1 : 1);
            if (to >= 0 && to < n) { level.index = to; settingsView.selectRow(to); }
        } else if (isOk(key)) {
            var info = settingsView.page.rows[level.index];
            if (!info) return true;
            if (info.page) {
                if (level.page === 'apps' || level.page === 'lg-apps') level.returnPage = info.page;
                settings.stack = settings.stack.concat([{ page: info.page, index: 0 }]);
                refreshSettings(1);
                navigationFeedback.settingsStep(true);
                if (info.page === 'apps' || info.page.indexOf('app:') === 0) refreshRunning();
            }
            else if (info.choices) {
                settings.stack = settings.stack.concat([{ page: 'choice:' + level.page + ':' + level.index,
                    parentPage: level.page, parentIndex: level.index, choiceOrder: info.choices.slice(),
                    index: Math.max(0, info.choices.indexOf(info.current)) }]);
                refreshSettings(1);
                navigationFeedback.settingsStep(true);
            }
            else if (info.pick) {
                if (info.checked) return true;
                info.pick();
                refreshSettings();
            }
            else if (info.input) nameDialog.edit(info.input.text, info.input.limit, info.input.save, info.input.title || info.label, info.note);
            else if (info.act) info.act();
        }
        return true;
    }

    // ---- Launch / relaunch ----
    function launchFocus(p) {
        for (var i = 0; p && p.focus && i < apps.length; i++) if (apps[i].id === p.focus) return i;
        return -1;
    }
    function openAt(index) {
        returningToDock = false;
        selected = index; shelfApp = index; page = 0; card = 0; pill = 0;
        armReveal();
        setMode(row(index) > 0 ? 'grid' : 'home');
        render();
    }
    /* The Home key (and homekey.js's Settings / Input buttons) relaunch ATLauncher with new parameters.
       Home coming back from another app returns to the app you were on; Home pressed while ATLauncher is already in
       front goes to the first app (row 0, column 0). `away`: ATLauncher's window lost focus since the last relaunch
       (an app opened over it); set by the host. */
    property bool away: false
    function relaunch(p) {
        p = p || {};
        renameAfterMenu = '';
        confirmDialog.dismiss(false);
        closeMenu();
        folderGrid.shown = false;
        if (nameDialog.visible) nameDialog.finish(false);
        launchParams = p;
        var wasAway = away;
        away = false;
        if (editing) finishEditing();
        visualEdit = false;
        if (p.activateType === 'settings') { if (!settings.open) openSettings(); return; }
        if (settings.open) closeSettings(true);
        var f = launchFocus(p);
        openAt(f >= 0 ? f : wasAway ? selected : 0);
    }

    // ---- Input ----
    function isOk(key) { return key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Select; }
    // LG's remote sends its own Back code (WebOS.Key_webOS_Back, passed in by main.qml) once the window takes Back.
    property var backKeys: []
    function isBack(key) { return key === Qt.Key_Escape || key === Qt.Key_Back || key === Qt.Key_Backspace || backKeys.indexOf(key) >= 0; }

    property double lastMove: 0
    // On the home screen, wait for a quiet gap after release so remote repeat pairs cannot turn a hold into a tap.
    // Settings activates its armed row once the same quiet gap confirms the release.
    // One continuous Select gesture may pass through the menu and pick up the same tile.
    property double selectStarted: 0
    Timer {
        id: dragHold
        interval: 32; repeat: true
        property string appId: ''
        function arm(id) { appId = id; restart(); }
        onTriggered: {
            var app = home.contextApp();
            if (!home.menuApp || home.menuApp.id !== appId || !app || app.id !== appId) { stop(); return; }
            if (okGap.running || !appMenu.shown || Date.now() - home.selectStarted < 1500) return;
            stop();
            home.closeMenu();
            if (folderGrid.shown) folderGrid.startEditing(); else home.startEditing();
        }
    }
    property bool okDown: false
    property bool okSuppress: false
    Timer {
        id: holdTimer
        interval: home.longPressMs
        onTriggered: {
            if (!home.okDown || confirmDialog.active) return;
            home.okDown = false;
            home.okSuppress = true;
            home.openAppMenu();
            if (home.menuApp) dragHold.arm(home.menuApp.id);
            home.pressTarget = '';
        }
    }
    Timer {
        id: okGap
        interval: 70
        onTriggered: {
            holdTimer.stop(); dragHold.stop();
            // A service reply can open a modal between key-down and this delayed key-up.
            if (confirmDialog.active) {
                home.okDown = false; home.okSuppress = false; home.pressTarget = '';
                if (settings.open) settingsView.releaseRow();
                return;
            }
            if (home.okSuppress) {
                home.okSuppress = false;
                if (settings.open && settingsView.releaseRow()) home.settingsKey(Qt.Key_Return, false);
                return;
            }
            if (home.okDown) { home.okDown = false; home.pressTarget = ''; if (folderGrid.shown) folderGrid.activate(); else home.press(); }
        }
    }

    Keys.onPressed: event.accepted = nameDialog.visible || keyDown(event.key, event.isAutoRepeat)
    Keys.onReleased: event.accepted = nameDialog.visible || keyUp(event.key, event.isAutoRepeat)

    function keyDown(key, repeat) {
        touchEditTimer();
        var back = isBack(key), handled = true;
        if (renameAfterMenu) {
            if (back) renameAfterMenu = '';
            return true;
        }
        if (confirmDialog.blocking) {
            if (back) confirmDialog.dismiss(false);
            else if (isOk(key)) {
                if (okGap.running) okGap.stop();
                else if (!repeat && !okDown && !okSuppress) {
                    okSuppress = true;
                    if (confirmDialog.shown) confirmDialog.dismiss(confirmDialog.choice === 1);
                }
            } else if (confirmDialog.shown && !confirmDialog.singleButton && (key === Qt.Key_Left || key === Qt.Key_Right))
                confirmDialog.choice = key === Qt.Key_Right ? 1 : 0;
            return true;
        }
        if (confirmDialog.active) return true;
        if (restoringMenuFocus) {
            if (appMenu.visible || repeat) return true;
            menuFocusDelay.stop();
            restoringMenuFocus = false;
        }
        if (appMenu.shown) {
            if (isOk(key)) {
                if (okGap.running) okGap.stop();
                else if (!okSuppress && !repeat && !okDown) { okSuppress = true; menuActivate(); }
            } else { dragHold.stop(); menuKey(key, back); }
            return true;
        }
        if (folderGrid.blocking && !settings.open) {
            if (!folderGrid.canNavigate && !back) return true;
            if (isOk(key)) {
                if (okGap.running) { okGap.stop(); return true; }
                if (!repeat && !okSuppress && !okDown) {
                    if (folderGrid.editing) { okSuppress = true; folderGrid.finishEditing(); }
                    else {
                        okDown = true; selectStarted = Date.now();
                        if (folderGrid.selected >= 0) { pressTarget = 'held'; holdTimer.restart(); }
                    }
                }
            } else if (back) {
                holdTimer.stop(); okDown = false; pressTarget = '';
                if (folderGrid.editing) folderGrid.finishEditing(); else folderGrid.shown = false;
            }
            else folderGrid.navigate(key);
            return true;
        }
        pointerLive = false;
        if (!settings.open && !appMenu.shown && visualEdit) {
            if (isOk(key)) {
                if (okGap.running) { okGap.stop(); return true; }  // a repeat pair: still held
                if (repeat || okSuppress) return true;
                okSuppress = true;
                if (editing) finishEditing();
                else chooseEditApp(selected);
                return true;
            }
            if (back) {
                if (editing) finishEditing();
                visualEdit = false;
                render();
                return true;
            }
            if (repeat && Date.now() - lastMove < repeatMs) return true;
            if (editing) editKey(key, false);
            else if (key === Qt.Key_Left) move(-1, 0);
            else if (key === Qt.Key_Right) move(1, 0);
            else if (key === Qt.Key_Up) move(0, -1);
            else if (key === Qt.Key_Down) move(0, 1);
            lastMove = Date.now();
            return true;
        }
        if (isOk(key)) {
            if (okGap.running) { okGap.stop(); return true; }      // a repeat pair: still held
            if (okSuppress || repeat || okDown) return true;
            if (settings.open) {
                okSuppress = true;
                if (settingsView.transitioning) settingsKey(key, false);
                else settingsView.holdRow();
                return true;
            }
            if (editing) { okSuppress = true; finishEditing(); return true; }
            okDown = true;
            if (mode !== 'shelf') { selectStarted = Date.now(); pressTarget = 'held'; holdTimer.restart(); }
            return true;
        }
        if (settings.open) {
            if (repeat && (back || settingsView.transitioning)) return true;
            return settingsKey(key, back);
        }
        if (repeat && Date.now() - lastMove < repeatMs) return true;
        if (editing) handled = editKey(key, back);
        else if (mode === 'shelf') handled = shelfKey(key, back);
        else if (back) {
            // tvOS: Back from the grid returns to the Dock; Back from the Dock returns to what was playing.
            if (row(selected) > 0) focusTile(selected % cols); else returnToPriorViewing();
        } else handled = gridKey(key);
        if (handled) lastMove = Date.now();
        else console.log('ATLauncher: unhandled key', key);
        return handled;
    }
    function keyUp(key, repeat) {
        if (!isOk(key)) return false;
        okGap.restart();
        return true;
    }

    // ---- App menu (hold OK on an app): Quit App (if running), Edit Home Screen, Delete App ----
    property var menuApp: null
    property bool restoringMenuFocus: false
    Timer {
        id: menuFocusDelay
        interval: 650
        onTriggered: home.restoringMenuFocus = false
    }
    function deletable(app) {
        var info = installed && installed[app.id];
        return !!info && !app.builtin && !info.systemApp && app.id.indexOf('com.webos.') !== 0 && app.id !== 'airplay';
    }
    function contextApp() { return folderGrid.shown ? folderGrid.members[folderGrid.selected] : apps[selected]; }
    function openAppMenu() {
        var app = contextApp();
        if (!app || app.gap || confirmDialog.blocking) return;
        menuApp = app;
        call('luna://com.webos.applicationManager/running', {}, function (r) {
            if (menuApp !== app) return;
            var running = ((r && r.running) || []).some(function (a) { return a.id === app.id; });
            var rows = [];
            if (running && !app.builtin) rows.push({ id: 'quit', label: Ui.text('Quit App'), glyph: 'quit' });
            rows.push({ id: 'edit', label: Ui.text('Edit Home Screen'), glyph: 'edit' });
            if (app.folder) {
                rows.push({ id: 'rename', label: Ui.text('Rename Folder'), glyph: 'pencil' });
            }
            else if (!app.input) rows.push({ id: 'move', label: Ui.text('Move to…') });
            if (onTv && app.id === Cat.SETTINGS_ID) rows.push({ id: 'launcher', label: Ui.text('Launcher Settings'), glyph: 'system' });
            if (deletable(app)) rows.push({ id: 'delete', label: Ui.text('Delete App'), glyph: 'delete', red: true });
            showMenu(rows);
        });
    }
    function showMenu(rows) {
        appMenu.rows = rows;
        appMenu.index = 0;
        var t = folderGrid.shown ? folderGrid.tileAt(folderGrid.selected) : tileAt(selected);
        var p = t ? t.mapToItem(home, t.width / 2, t.height / 2) : Qt.point(960, 540);
        var edge = tileW * 1.188 / 2, gap = 34;
        var onRight = folderGrid.shown ? p.x + edge + gap + appMenu.width <= width - 24 : selected % cols < cols / 2;
        var left = onRight ? p.x + edge + gap : p.x - edge - gap - appMenu.width;
        var tileTop = p.y - 75 * 1.188;
        var bottomInset = !folderGrid.shown && row(selected) === 0 ? 82 : 24;
        var top = Math.max(24, Math.min(height - bottomInset - appMenu.height, tileTop));
        appMenu.place(left, top, onRight ? left : left + appMenu.width, tileTop + 12);
    }
    function closeMenu(restoreFocus) {
        menuFocusDelay.stop();
        restoringMenuFocus = !!restoreFocus && appMenu.shown;
        folderMenu.shown = false;
        appMenu.shown = false;
        menuApp = null;
        if (restoringMenuFocus && !appMenu.visible) menuFocusDelay.restart();
    }
    function menuKey(key, back) {
        if (folderMenu.shown) {
            if (back || key === Qt.Key_Left) folderMenu.shown = false;
            else if (key === Qt.Key_Up) folderMenu.index = Math.max(0, folderMenu.index - 1);
            else if (key === Qt.Key_Down) folderMenu.index = Math.min(folderMenu.rows.length - 1, folderMenu.index + 1);
            return true;
        }
        if (back) { closeMenu(true); return true; }
        if (key === Qt.Key_Right && appMenu.rows[appMenu.index].id === 'move') { menuActivate(); return true; }
        if (key === Qt.Key_Up) appMenu.index = Math.max(0, appMenu.index - 1);
        else if (key === Qt.Key_Down) appMenu.index = Math.min(appMenu.rows.length - 1, appMenu.index + 1);
        return true;
    }
    function menuActivate() {
        var row = appMenu.rows[appMenu.index], app = menuApp;
        if (!row || !app) return closeMenu();
        if (folderMenu.shown) {
            var target = folderMenu.rows[folderMenu.index].id;
            closeMenu(); moveToFolder(app, target);
        } else if (row.id === 'move') {
            var destinations = (prefs.folders || []).filter(function (f) {
                return !folderGrid.shown || f.id !== folderGrid.folderId;
            }).map(function (f) { return { id: f.id, label: f.name }; });
            if (folderGrid.shown) destinations.push({ id: '', label: Ui.text('Home Screen') });
            else destinations.unshift({ id: 'new', label: Ui.text('New Folder') });
            folderMenu.rows = destinations;
            folderMenu.index = 0;
            var overlap = appMenu.width * 0.09;
            var side = appMenu.x + appMenu.width - overlap;
            var x = Math.min(side, width - 24 - folderMenu.width);
            var rowY = appMenu.y + appMenu.verticalPad + (Math.min(9, appMenu.index) + 0.5) * appMenu.rowH;
            var y = Math.max(24, Math.min(height - folderMenu.height - 96, rowY + 3 - folderMenu.verticalPad - folderMenu.rowH / 2));
            folderMenu.place(x, y, appMenu.x + appMenu.width - appMenu.pad - 18, rowY);
        } else if (row.id === 'rename') {
            renameAfterMenu = app.id;
            closeMenu();
            openFolderForRenameWhenReady();
        } else if (row.id === 'launcher') {
            closeMenu();
            openSettings();
        } else if (row.id === 'edit') {
            closeMenu();
            if (folderGrid.shown) folderGrid.startEditing(); else startEditing();
        } else if (row.id === 'delete' || row.id === 'quit') {
            if (row.id === 'quit') askQuit(app, true); else askDelete(app, true);
            closeMenu();
            if (!appMenu.visible) confirmDialog.present(true);
        } else closeMenu();
    }
    function askDelete(app, afterMenu) {
        confirmDialog.prepare(Ui.text('Delete “%1”?', Ui.appName(app)),
                              Ui.text('Deleting this app will also delete its data.'),
                              Ui.text('Delete'), 'destructive', function () {
            deleteApp(app);
            if (settings.open) {
                settings.stack = settings.stack.slice(0, -1);
                refreshSettings();
            }
        });
        if (!afterMenu) confirmDialog.present(false);
    }
    property var removalRequests: ({})
    property var fadingRemovals: ({})
    property var pendingInventory: null

    function deleteApp(app) {
        var info = installed && installed[app.id];
        if (!info || !deletable(app) || removalRequests[app.id]) return;
        var request = { name: Ui.appName(app), deadline: Date.now() + 15000 };
        removalRequests[app.id] = request;
        appsRefresh.start();
        var dev = (info.folderPath || '').indexOf('/media/developer/') === 0;
        call(dev ? 'luna://com.webos.appInstallService/dev/remove' : 'luna://com.webos.appInstallService/remove', { id: app.id }, function (r) {
            if (removalRequests[app.id] !== request) return;
            if (!r || r.returnValue !== true) {
                delete removalRequests[app.id];
                reportFailure(Ui.text('Unable to Delete “%1”', request.name), r);
            } else readApps();
        });
    }
    // An installer acknowledgement is not an inventory change. Animate only confirmed removals.
    function receiveInventory(map) {
        var fading = {}, newFade = false;
        Object.keys(removalRequests).forEach(function (id) {
            if (!map[id] && installed && installed[id]) {
                fading[id] = true;
                if (!fadingRemovals[id]) newFade = true;
            }
        });
        if (Object.keys(fading).length) {
            pendingInventory = map;
            fadingRemovals = fading;
            if (newFade) removalFinish.restart();
        } else {
            removalFinish.stop();
            pendingInventory = null;
            fadingRemovals = {};
            installed = map;
            updateApps();
        }
    }
    Timer {
        id: removalFinish; interval: FocusMotion.tileExitMs
        onTriggered: {
            Object.keys(home.fadingRemovals).forEach(function (id) { delete home.removalRequests[id]; });
            home.installed = home.pendingInventory;
            home.pendingInventory = null;
            if (home.pendingMove) home.finishFolderMove(); else home.updateApps(true);
            home.fadingRemovals = {};
        }
    }
    Timer {
        id: appsRefresh; interval: 850; repeat: true
        onTriggered: {
            var requests = home.removalRequests;
            Object.keys(requests).forEach(function (id) {
                if (Date.now() >= requests[id].deadline && !home.fadingRemovals[id]) {
                    confirmDialog.alert(Ui.text('Unable to Confirm Removal of “%1”', requests[id].name),
                                        Ui.text('The TV hasn’t confirmed that the app was deleted.'));
                    delete requests[id];
                }
            });
            if (Object.keys(requests).length) home.readApps();
            else stop();
        }
    }

    // ---- Timers ----
    Timer { id: revealTimer; interval: 0; property int index: -1; onTriggered: home.reveal(index) }
    Timer {
        id: carouselTimer
        property string heldPage: ''
        property double deadline: 0
        onTriggered: {
            var remaining = deadline - Date.now();
            if (remaining > 0 && remaining <= home.carouselMs) {
                interval = Math.min(500, remaining);
                restart();
            } else home.turnPage(1, true);
        }
    }
    Timer {
        id: dockDwell
        interval: 16; repeat: true
        property double seatedAt: 0
        running: home.returningToDock && home.dockSeated && home.mode === 'home'
        onRunningChanged: if (running) seatedAt = Date.now()
        onTriggered: {
            var elapsed = Date.now() - seatedAt;
            if (elapsed >= 0 && elapsed < 380) return;
            home.returningToDock = false;
            if (home.shelfApp !== home.selected) {
                home.commitShelf();
            } else { home.showReadyPicture(home.selected); home.render(); }
        }
    }
    Timer {
        id: shelfTimer
        interval: home.shelfDwellMs
        onTriggered: home.commitShelf()
    }
    Timer { id: toastTimer; interval: 3200; onTriggered: toastBox.shown = false }

    // ==================================================================================================================
    // Scene

    Item {
        id: menuScene
        anchors.fill: parent
        visible: !settings.open
        Item {
            id: launcherScene; anchors.fill: parent
            Item { id: homeScene; anchors.fill: parent; enabled: !folderGrid.blocking && !home.renameAfterMenu }
            Item { id: folderLayer; anchors.fill: parent; z: 1 }
        }
        MouseArea {
            anchors.fill: parent; z: 1
            visible: appMenu.shown || (home.restoringMenuFocus && appMenu.visible)
            acceptedButtons: Qt.AllButtons
            onClicked: if (appMenu.shown) home.closeMenu(true)
            onWheel: wheel.accepted = true
        }
    }

    Item {
        id: shelfBackground
        parent: homeScene; z: -2; anchors.fill: parent
    }
    Loader {
        id: folderGlass
        anchors.fill: parent; visible: false
        active: home.apps.some(function (app) { return !!app.folder; })
        sourceComponent: PosterBlur { scene: shelfBackground }
    }
    Backdrop {
        parent: shelfBackground; z: -1
        id: backdrop
        artSize: home.art4k ? Qt.size(3840, 2160) : Qt.size(1920, 1080)
        gridFrost: home.gridFrost
        gridShade: home.gridShade
        frostLevel: settings.open ? 1 : 0
        onShown: { home.shownScene = scene; shelfFaces.display(scene, front); home.scheduleCarousel(); }
        onTurningChanged: if (!turning && home.carouselFull && !home.filmDetails && pagerIdle.running) pagerIdle.arm()
        onBridgeFinished: {
            var app = home.apps[home.shelfApp];
            if (app && app.id === provider && home.page === 1 && home.selected === home.shelfApp &&
                    !home.grid && !home.editing && home.style === 'carousel') {
                home.page = 0;
                home.render(false, {direction: -1, automatic: true, landing: true});
            }
        }
        Behavior on frostLevel { NumberAnimation { duration: 400 } }
    }

    Item {
        id: homeLayer
        parent: homeScene
        anchors.fill: parent

        // A dark Settings shelf already has contrast. Blend the scrims with the two scenes.
        readonly property real scrimAmount: (backdrop.back.scene && backdrop.back.scene.darkSettingsShelf ? 0 : 1) * (1 - backdrop.mix)
                                         + (backdrop.front.scene && backdrop.front.scene.darkSettingsShelf ? 0 : 1) * backdrop.mix
        ShelfScrim { parent: shelfBackground; visible: !backdrop.wallDissolve && !home.carouselFull; opacity: homeLayer.scrimAmount }
        Rectangle {
            parent: shelfBackground
            anchors.bottom: parent.bottom
            width: parent.width; height: 590
            opacity: home.filmDetailOpacity
            visible: opacity > 0
            gradient: Gradient {
                GradientStop { position: 0; color: 'transparent' }
                GradientStop { position: 0.06; color: '#09000000' }
                GradientStop { position: 0.61; color: '#7e000000' }
                GradientStop { position: 0.81; color: '#a4000000' }
                GradientStop { position: 1; color: '#c0000000' }
            }
        }

        // ---- Clock + avatar pill ----
        Item {
            id: status
            parent: homeScene
            z: 1 // Above the entire moving shelf and drawer, including during the pill's exit.
            x: 1920 - 50 - width
            y: 50
            width: Math.ceil(statusRow.implicitWidth) + 26
            height: 60
            transformOrigin: Item.Right
            scale: 1
            opacity: 1
            visible: opacity > 0
            state: home.statusShown ? "" : "concealed"
            states: State {
                name: "concealed"
                PropertyChanges { target: status; scale: 0.80; opacity: 0 }
            }
            transitions: [
                Transition {
                    to: "concealed"
                    NumberAnimation { property: "scale"; duration: 260; easing.type: Easing.Bezier; easing.bezierCurve: [0.26,0.24,0.14,1,1,1] }
                    NumberAnimation { property: "opacity"; duration: 260; easing.type: Easing.Bezier; easing.bezierCurve: [0.31,0.27,0.17,0.91,1,1] }
                },
                Transition {
                    from: "concealed"
                    NumberAnimation { property: "scale"; duration: 240; easing.type: Easing.Bezier; easing.bezierCurve: [0.19,0.02,0.22,1,1,1] }
                    NumberAnimation { property: "opacity"; duration: 240; easing.type: Easing.Bezier; easing.bezierCurve: [0.20,0.13,0.11,1,1,1] }
                }
            ]
            Glass {
                id: statusGlass
                anchors.fill: parent
                sampleScale: status.scale
                screenX: status.x + status.width * (1 - sampleScale)
                screenY: status.y + status.height * (1 - sampleScale) / 2
                lightA: backdrop.back.brightness; sharpA: backdrop.back.sharp; frostA: backdrop.back.frost
                lightB: backdrop.front.brightness; sharpB: backdrop.front.sharp; frostB: backdrop.front.frost
                shiftA: backdrop.back.pictureShift; shiftB: backdrop.front.pictureShift
                pageDirection: backdrop.pageDirection; pageEdge: backdrop.pageEdge
                fade: backdrop.mix
                radius: height / 2; edge: 18
                band: 0.26 * radius; bend: 0.72 * radius
                rimSource: pillSample
                capsuleHighlights: true
                frosted: Math.max(backdrop.frostLevel, home.gridFrost)
                dark: 0.18
                bodyTint: Qt.rgba(0.46, 0.46, 0.48, 0.21)
            }
            ShaderEffectSource {
                id: pillSample
                visible: false; smooth: true
                sourceItem: status.visible ? shelfBackground : null
                sourceRect: Qt.rect(statusGlass.screenX, statusGlass.screenY,
                                    status.width * status.scale, status.height * status.scale)
                textureSize: Qt.size(Math.ceil(status.width), Math.ceil(status.height))
            }
            Row {
                id: statusRow
                x: parent.width - width - 6
                height: parent.height
                spacing: 10
                Text {
                    id: clock
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: Style.face(text); font.weight: Font.DemiBold; font.pixelSize: 26
                    color: Qt.rgba(1, 1, 1, 0.60)
                    function update() {
                        var now = new Date();
                        text = home.formatClock(now);
                        settingsView.localHour = now.getHours();
                    }
                    Component.onCompleted: update()
                    Timer { interval: 15000; repeat: true; running: true; onTriggered: clock.update() }
                }
                Rectangle {
                    width: 48; height: 48; radius: 24
                    anchors.verticalCenter: parent.verticalCenter
                    antialiasing: true
                    gradient: Gradient { GradientStop { position: 0; color: '#8e8e93' } GradientStop { position: 1; color: '#48484a' } }
                    Image {
                        id: avatarImage
                        anchors.fill: parent
                        source: home.initial ? '' : 'icons/profile-avatar.png'
                        sourceSize: Qt.size(96, 96)
                        visible: false
                    }
                    ShaderEffect {
                        anchors.fill: parent
                        visible: !home.initial
                        property variant source: avatarImage
                        fragmentShader: "
                            varying highp vec2 qt_TexCoord0;
                            uniform sampler2D source;
                            uniform lowp float qt_Opacity;
                            void main() {
                                highp float edge = (0.5 - distance(qt_TexCoord0, vec2(0.5))) * 48.0;
                                gl_FragColor = texture2D(source, qt_TexCoord0) * (clamp(edge + 0.5, 0.0, 1.0) * qt_Opacity);
                            }"
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: !!home.initial
                        text: home.initial
                        color: 'white'
                        font.family: Style.face(text); font.weight: Font.DemiBold; font.pixelSize: 20
                    }
                }
            }
        }

        // Keep at most the Dock's first recommendations and the selected grid app decoded.
        Image {
            id: rewindPicture
            visible: false; asynchronous: true; sourceSize: backdrop.artSize; fillMode: Image.PreserveAspectCrop
            source: {
                var items = home.itemsOf(home.shelfApp);
                return home.mode === 'home' && home.style === 'carousel' && items.length > 2 &&
                       home.page === items.length - 1 ? items[1].backdrop : '';
            }
        }
        Repeater {
            id: firstPictures
            model: home.cols + 1
            Image {
                readonly property int appIndex: index < home.cols ? index : home.shelfApp >= home.cols ? home.shelfApp : -1
                visible: false; asynchronous: true; cache: true
                fillMode: Image.PreserveAspectCrop; sourceSize: backdrop.artSize
                source: appIndex >= 0 ? home.firstPicture(appIndex) : ''
                onStatusChanged: if (status === Image.Ready) home.showReadyPicture(appIndex)
            }
        }
        // At most three cards fit across the screen. The first uses the backdrop's existing texture.
        Repeater {
            id: wallPictures
            model: 2 * (home.cols + 1)
            Image {
                readonly property int groupIndex: Math.floor(index / 2)
                readonly property int appIndex: groupIndex < home.cols ? groupIndex : home.shelfApp >= home.cols ? home.shelfApp : -1
                readonly property var recommendation: home.apps[appIndex] && home.apps[appIndex].style === 'row' &&
                    !home.prefs.tmdbOff ? home.itemsOf(appIndex)[1 + index % 2] : null
                source: recommendation && recommendation.card || ''
                sourceSize: Qt.size(1280, 720); fillMode: Image.PreserveAspectCrop
                visible: false; asynchronous: true
            }
        }
        // The shelf app's TMDB logos, fetched ahead (TitleMark's decode width and fill mode: the image cache keys on both): each
        // show's title is ready when the carousel flips to it, instead of its name showing until the logo downloads.
        Repeater {
            model: home.tmdbStyle(home.shelfApp) === 'carousel' ? home.itemsOf(home.shelfApp).map(function (it) { return it.logo || ''; }) : []
            Image { visible: false; asynchronous: true; source: modelData; sourceSize.width: 700; fillMode: Image.PreserveAspectFit }
        }
        // The carousel's previous and next backdrops, decoded ahead (as SceneLayer decodes them), so a flip starts its
        // dissolve at once.
        Repeater {
            model: {
                var items = home.styleOf(home.shelfApp) === 'carousel' ? home.itemsOf(home.shelfApp) : [], n = items.length;
                return n > 1 ? [items[(home.page + 1) % n].backdrop, items[(home.page + n - 1) % n].backdrop] : [];
            }
            Image { visible: false; asynchronous: true; source: modelData; sourceSize: backdrop.artSize; fillMode: Image.PreserveAspectCrop }
        }
        Column {
            id: shelfHint
            z: 0.5
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property bool full: home.prefs.shelfHint === 'full'
            y: home.barY - (full ? 69 : 41)
            spacing: 5
            readonly property bool carouselVisible: !!home.shownScene && home.shownScene.style === 'carousel' &&
                !!home.shownScene.item && (home.mode === 'home' || home.editing)
            readonly property bool settled: home.gridProgress === 0 && ((!home.returningToDock && home.shelfDirection !== 0) ||
                (home.apps[home.selected] && home.shownScene && home.apps[home.selected].id === home.shownScene.appId))
            readonly property bool on: carouselVisible && (home.editing || settled) && !settings.open && !folderGrid.blocking && !confirmDialog.blocking
            opacity: hintFade.progress
            visible: opacity > 0
            TimedBlend { id: hintFade; active: shelfHint.on; inMs: 480; outMs: home.grid ? 145 : 480 }
            ShelfHintArrow {
                anchors.horizontalCenter: parent.horizontalCenter
                background: backdrop
                screenX: shelfHint.x + x
                screenY: shelfHint.y + y
            }
            Text {
                visible: shelfHint.full
                text: Ui.text('Swipe up for full screen')
                font.family: Style.face(text); font.pixelSize: 22; font.weight: Font.DemiBold
                color: Qt.rgba(1, 1, 1, 0.72)
            }
        }

        Item {
            id: shelfFaces
            parent: shelfBackground; anchors.fill: parent
            property int current: -1
            function display(scene, layer) {
                var old = current >= 0 ? faces.itemAt(current) : null;
                // Browsing within a wall keeps its card delegates, scroll and keyboard focus.
                if (old && old.scene && (old.scene.key === scene.key || (scene.style === 'row' &&
                    old.scene.style === 'row' && old.scene.appId === scene.appId))) {
                    old.scene = scene;
                    old.pictureLayer = layer;
                    return;
                }
                if (old) old.active = false;
                current = current === 0 ? 1 : 0;
                var next = faces.itemAt(current);
                if (next) next.enter(scene, layer);
            }
            Repeater {
                id: faces; model: 2
                ShelfFace {
                    parent: backdrop.wallDissolve && pictureLayer ? pictureLayer : shelfFaces
                    groupWithPicture: backdrop.wallDissolve
                    homeView: home
                }
            }
            function cardAt(area, x, y) {
                var face = current >= 0 ? faces.itemAt(current) : null;
                return face && face.visible && face.wall ? face.cardAt(area, x, y) : -1;
            }
        }

        // A stationary pointer must not acquire a card when a new wall slides underneath it.
        MouseArea {
            id: shelfPointer
            width: home.width; height: 770
            enabled: (home.mode === 'home' || (home.mode === 'shelf' && home.style === 'row')) &&
                !home.menuApp && !home.restoringMenuFocus && !home.settingsOpenNow() && !home.editing && !home.visualEdit
            hoverEnabled: home.pointerEnabled
            property point last: Qt.point(-1, -1)
            onEntered: last = Qt.point(mouseX, mouseY)
            onExited: last = Qt.point(-1, -1)
            onPositionChanged: {
                var moved = last.x >= 0 && (mouse.x !== last.x || mouse.y !== last.y);
                last = Qt.point(mouse.x, mouse.y);
                if (moved && home.interactiveShelf === 'row') selectCard(mouse.x, mouse.y);
            }
            function selectCard(x, y) {
                var index = shelfFaces.cardAt(shelfPointer, x, y);
                if (index < 0) return false;
                if (home.mode !== 'shelf' || index !== home.card) {
                    home.card = index; home.setMode('shelf'); home.render();
                }
                return true;
            }
            onClicked: {
                if (home.interactiveShelf === 'carousel') home.enterShelf();
                else if (home.interactiveShelf === 'row' && selectCard(mouse.x, mouse.y)) home.press();
            }
        }

        MouseArea {
            anchors.fill: parent
            visible: home.carouselFull
            hoverEnabled: home.pointerEnabled
            onPositionChanged: if (home.pointerEnabled) pagerIdle.arm()
            onClicked: { if (!home.filmDetails) home.press(); else pagerIdle.arm(); }
        }

        Repeater {
            model: 2
            FilmPage {
                pictureLayer: backdrop.layerAt(index)
                homeView: home
            }
        }
        FilmPager {
            onScreen: home.carouselFull && (home.filmDetails || pagerIdle.running)
            count: home.carouselFull ? home.itemsOf(home.shelfApp).length : 0
            background: backdrop
            onNavigate: home.shelfKey(step < 0 ? Qt.Key_Left : Qt.Key_Right, false)
        }

        // ---- Dock glass (moves with the Dock row) ----
        Shadow {
            x: dockGlass.x - blur
            y: dockGlass.y - blur + dy
            shapeW: dockGlass.width; shapeH: dockGlass.height
            radius: dockGlass.radius; rightRadius: dockGlass.rightRadius
            blur: 44; dy: 4; strength: 0.035
        }
        Glass {
            id: dockGlass
            property Item firstTile
            property Item lastTile
            function syncEnds() {
                firstTile = tileRepeater.itemAt(0);
                lastTile = tileRepeater.itemAt(home.cols - 1);
            }
            readonly property real leftLift: firstTile ? firstTile.scaleLight : 0
            readonly property real rightLift: lastTile ? lastTile.scaleLight : 0
            x: home.barX - 11 * leftLift
            y: home.barY + home.dockShift
            width: home.width - x - (home.barX - 11 * rightLift)
            height: 230
            lightA: backdrop.back.brightness; sharpA: backdrop.back.sharp; frostA: backdrop.back.frost
            lightB: backdrop.front.brightness; sharpB: backdrop.front.sharp; frostB: backdrop.front.frost
            shiftA: backdrop.back.pictureShift; shiftB: backdrop.front.pictureShift
            pageDirection: backdrop.pageDirection; pageEdge: backdrop.pageEdge
            fade: backdrop.mix
            radius: 71 - 9 * leftLift
            rightRadius: 71 - 9 * rightLift
            edge: 36
            // Sample the same frost as the backdrop throughout drawer travel.
            frosted: Math.max(backdrop.frostLevel, home.gridFrost)
        }

        // ---- App icons: the Dock row and the grid below it ----
        Rectangle {
            anchors.fill: parent; z: 1
            color: "black"; opacity: appMenu.shown && !folderGrid.blocking ? 0.30 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }
        ListModel { id: appModel }
        Connections {
            target: appModel
            onRowsMoved: Qt.callLater(dockGlass.syncEnds)
        }
        Repeater {
            id: tileRepeater
            model: appModel
            onCountChanged: Qt.callLater(dockGlass.syncEnds)
            delegate: Tile {
                id: tileItem
                readonly property int r: Math.floor(index / home.cols)
                app: (home.rev, home.appById[aid] || ({}))
                visible: !app.gap
                departing: !!home.fadingRemovals[aid] || !!(home.pendingMove && !home.pendingMove.source && home.pendingMove.id === aid)
                enabled: !departing
                appearOnInsert: !!(home.arrivingMove && !home.arrivingMove.target && home.arrivingMove.id === aid)
                folderContent: folderComponent
                property real layoutColumn: index % home.cols
                property real layoutRow: r
                Behavior on layoutColumn { enabled: home.editing || layoutSettle.running; ReorderAnimation {} }
                Behavior on layoutRow { enabled: home.editing || layoutSettle.running; ReorderAnimation {} }
                readonly property real dockY: home.dockTop + home.dockShift
                readonly property real gridY: home.gridTop + home.gridShift
                x: home.marginX + layoutColumn * (home.tileW + home.gap)
                y: layoutRow < 1 ? dockY + (gridY - dockY) * layoutRow : gridY + (layoutRow - 1) * home.rowPitch
                inGrid: r > 0
                focused: index === home.focusIndex
                editing: home.editing
                suppressLabel: home.restoringMenuFocus
                readonly property bool ownsMenu: focused && !!home.menuApp && home.menuApp.id === app.id
                menuSelected: ownsMenu && appMenu.shown
                holding: focused && !folderGrid.blocking && (home.pressTarget === 'held' || (ownsMenu && !appMenu.shown) || (pointer.pressed && !home.menuApp && !home.editing && !home.visualEdit))
                pressed: focused && home.pressTarget === 'tile'
                MouseArea {
                    anchors.fill: parent
                    id: pointer
                    pressAndHoldInterval: home.longPressMs
                    hoverEnabled: home.pointerEnabled
                    onPressed: home.selectStarted = Date.now()
                    onReleased: dragHold.stop()
                    onCanceled: dragHold.stop()
                    onPressAndHold: {
                        if (home.editing || home.visualEdit || home.settingsOpenNow() || home.menuApp || home.restoringMenuFocus) return;
                        home.focusTile(index);
                        home.openAppMenu();
                        if (home.menuApp) dragHold.arm(home.menuApp.id);
                    }
                    property point last: Qt.point(-1, -1)
                    function screenPoint(x, y) {
                        var p = mapToItem(null, x, y);
                        return Qt.point(Math.round(p.x), Math.round(p.y));
                    }
                    onEntered: last = screenPoint(mouseX, mouseY)
                    onExited: last = Qt.point(-1, -1)
                    onPositionChanged: {
                        var g = screenPoint(mouse.x, mouse.y);
                        var moved = last.x >= 0 && (g.x !== last.x || g.y !== last.y);
                        last = g;
                        if (!moved) return;
                        home.touchEditTimer();
                        home.pointerLive = true;
                        if (!home.editing && !home.menuApp && !home.restoringMenuFocus && Date.now() > home.pointerLockUntil && !home.settingsOpenNow()) home.focusTile(index);
                    }
                    onClicked: {
                        if (home.settingsOpenNow() || home.menuApp || home.restoringMenuFocus) return;
                        home.touchEditTimer();
                        if (home.editing) { home.placeEditApp(index); return; }
                        if (home.visualEdit) { home.chooseEditApp(index); return; }
                        home.focusTile(index);
                        home.press();
                    }
                }
            }
        }


    }
    function settingsOpenNow() { return settings.open; }

    // LG Magic Remote: the scroll wheel moves one row per notch (throttled).
    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.NoButton
        property double at: 0
        onWheel: {
            home.touchEditTimer();
            if (Date.now() - at < 280 || !wheel.angleDelta.y || home.editing || home.restoringMenuFocus) return;
            at = Date.now();
            var down = wheel.angleDelta.y < 0;
            if (settings.open) { home.settingsKey(down ? Qt.Key_Down : Qt.Key_Up, false); return; }
            if (home.visualEdit) { home.move(0, down ? 1 : -1); return; }
            if (home.mode === 'shelf') { if (down) home.shelfKey(Qt.Key_Down, false); return; }
            home.gridKey(down ? Qt.Key_Down : Qt.Key_Up);
        }
    }

    // ---- App menu (hold OK on an app) ----
    Component {
        id: folderComponent
        FolderGrid {
            overlay: folderLayer
            thumbnailBackdrop: folderGlass.item ? folderGlass.item.texture : null
            backdropSize: Qt.size(shelfBackground.width, shelfBackground.height)
            homeTile: parent ? parent.hostTile : null
            homeLight: homeTile ? homeTile.focusLight : 0
            reflowing: layoutSettle.running
            fadingRemovals: home.fadingRemovals
            leavingId: home.pendingMove && home.pendingMove.source === folderId ? home.pendingMove.id : ''
            arrivingId: home.arrivingMove && home.arrivingMove.target === folderId ? home.arrivingMove.id : ''
            folder: homeTile ? homeTile.app : null
            backgroundItem: homeScene
            onLaunchMember: { shown = false; home.launch(member); }
            onRenameRequested: home.renameFolder(folder)
            menuMember: shown && appMenu.shown && home.menuApp ? home.menuApp.id : ''
            inputBlocked: !!home.menuApp || home.restoringMenuFocus || confirmDialog.active || nameDialog.visible
            suspendFocus: home.restoringMenuFocus || confirmDialog.active || nameDialog.visible
            holding: home.pressTarget === 'held'
            holdInterval: home.longPressMs
            onMenuRequested: { home.openAppMenu(); if (home.menuApp) dragHold.arm(home.menuApp.id); }
            onPointerHeld: home.selectStarted = Date.now()
            onPointerReleased: dragHold.stop()
            onReorderRequested: home.reorderFolderMember(folderId, memberId, targetId)
            onBlockingChanged: if (!blocking) home.pointerLockUntil = Date.now() + 240
            onShownChanged: if (!shown && home.menuApp && !home.menuApp.folder) home.closeMenu()
        }
    }

    AppMenu {
        id: appMenu
        onRevealChanged: home.openFolderForRenameWhenReady()
        primary: true
        parent: menuScene; z: 2
        inactive: folderMenu.shown
        sceneSource: launcherScene
        onVisibleChanged: if (!visible) {
            if (home.restoringMenuFocus) menuFocusDelay.restart();
            confirmDialog.present(true);
        }
        onHovered: index = row
        onActivated: { folderMenu.shown = false; index = row; home.menuActivate(); }
    }

    AppMenu {
        id: folderMenu
        sceneSource: menuScene
        onHovered: index = row
        onActivated: { index = row; home.menuActivate(); }
    }

    // ---- Settings ----
    SettingsView {
        id: settingsView
        appearance: home.prefs.appearance || 'Automatic'
        opened: settings.open
        suspendFocus: confirmDialog.active
        reveal: settingsFade.progress
        pointerEnabled: home.pointerEnabled
        onDeferredKeyReady: if (settings.open && !confirmDialog.active && !nameDialog.visible)
                                home.settingsKey(key, home.isBack(key))
        onHovered: if (settings.open) { var level = settings.stack[settings.stack.length - 1]; level.index = row; settingsView.selectRow(row); }
        onClicked: if (settings.open) { hovered(row); home.settingsKey(Qt.Key_Return, false); }
        TimedBlend { id: settingsFade; active: settings.open; inMs: 250; outMs: 300 }
    }

    ConfirmDialog {
        id: confirmDialog
        lightAppearance: settingsView.light
        onActiveChanged: if (!active && !notices.length && !settings.open) {
            home.restoringMenuFocus = true;
            menuFocusDelay.restart();
        }
        sceneSource: settings.open ? settingsView : menuScene
        anchors.fill: parent
    }

    RenameDialog {
        id: nameDialog
        lightAppearance: settings.open && settingsView.light
        anchors.fill: parent
        backKeys: home.backKeys
        backgroundItem: settings.open ? settingsView : folderGrid.blocking ? folderLayer : homeScene
        onClosed: home.forceActiveFocus()
    }

    // ---- Toast ----
    Rectangle {
        id: toastBox
        property bool shown: false
        anchors.horizontalCenter: parent.horizontalCenter
        y: shown ? 60 : 30
        width: toastText.width + 68
        height: 68
        radius: 30
        color: Qt.rgba(40 / 255, 40 / 255, 46 / 255, 0.92)
        opacity: shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 300 } }
        Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        Text {
            id: toastText
            anchors.centerIn: parent
            font.family: Style.face(text); font.weight: Font.Medium; font.pixelSize: 25
            color: 'white'
        }
    }

    /* One-time import of an arrangement, e.g. from another launcher: DATA_DIR/import.json with
       { "id": "<any new value>", "order": [app ids], "hidden": [app ids], "prefs": {...} }. Applied once per "id". */
    function importArrangement() {
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            var m;
            try { m = JSON.parse(xhr.responseText); } catch (e) { return; }
            if (!m || !m.id || Store.get('importId', '') === m.id) return;
            Store.set('importId', m.id);
            if (m.order) Store.set('order', m.order);
            if (m.hidden) Store.set('hidden', m.hidden);
            if (m.prefs) {
                var p = prefs; for (var k in m.prefs) p[k] = m.prefs[k];
                prefs = p; Store.set('prefs', p);
            }
            toast(Ui.text('Imported your Home Screen arrangement.'));
            updateApps();
        };
        xhr.open('GET', onTv ? 'file://' + Cat.DATA_DIR + '/import.json' : Qt.resolvedUrl('import.json'));
        try { xhr.send(); } catch (e) {}
    }

    /* The letter in the circle next to the clock: profile.json's "initial", chosen during setup (atlauncher.sh enable,
       or atlauncher.sh initial X). Without one, a person icon. */
    property string profileDefault: ''
    readonly property string initial: typeof prefs.profileInitial === 'string' ? prefs.profileInitial : profileDefault
    function loadProfile() {
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            var p;
            try { p = JSON.parse(xhr.responseText); } catch (e) { return; }
            profileDefault = p && typeof p.initial === 'string' ? p.initial.trim().slice(0, 1).toUpperCase() : '';
        };
        xhr.open('GET', onTv ? 'file://' + Cat.DATA_DIR + '/profile.json' : Qt.resolvedUrl('profile.json'));
        try { xhr.send(); } catch (e) {}
    }

    // Start-up.
    Component.onCompleted: {
        readLayerCatalog();
        loadProfile();
        loadTmdbKey();
        prefs = Store.get('prefs', {}) || {};
        tmdbContext = Locale.context(localeOptions());
        cacheFresh = loadCache();
        readTvLocale();
        sources = Store.get('inputInventory', []) || [];
        readSources();
        updateApps();
        readApps();
        importArrangement();
        var p = launchParams || {};
        if (launchFocus(p) >= 0) openAt(launchFocus(p)); else openAt(0);
        if (p.activateType === 'settings') openSettings();
    }
}
