.pragma library
/* Apps ATLauncher knows (display names, TMDB providers, the Top Shelf style), and the Home Screen arrangement rules.
   An app's tile is its Apple TV icon from the App Store (storeicons.py, optional) or its own webOS icon (IconTile; the
   TV's own icons for its inputs, Internet, App Store and AirPlay) and its Top Shelf is the bundled splash in art/ for
   the popular apps, else its own splash, both copied from the TV by tools/apps-watch.sh into DATA_DIR. Your own art in
   DATA_DIR/custom/icons (500x300 tiles) and DATA_DIR/custom/art (1920x1080 splashes), named <app id>.png|jpg, is
   used first.
   The first six apps form the Dock; only Dock apps show TMDB shows. */

var COLS = 6;

// Keep existing tile delegates alive when an app is moved, added or removed.
function syncAppModel(model, ids) {
    for (var i = 0; i < ids.length; ++i) {
        if (i < model.count && model.get(i).aid === ids[i]) continue;
        var j = i + 1;
        while (j < model.count && model.get(j).aid !== ids[i]) ++j;
        if (j < model.count) model.move(j, i, 1);
        else model.insert(i, {aid: ids[i]});
    }
    if (model.count > ids.length) model.remove(ids.length, model.count - ids.length);
}

var OWN_ID = 'com.ratelimits.atlauncher';
var APP_DIR = '/media/developer/apps/usr/palm/applications/' + OWN_ID;
var DATA_DIR = '/var/lib/atlauncher';
var SETTINGS_ID = 'atlauncher.settings';
var ESCAPE_ID = 'com.webos.app.home';
var APP_STORE_ID = 'com.webos.app.discovery';

// Presentation defaults and initial Dock order. webOS determines the group of each installed app.
var KNOWN = [
    { id: 'netflix', name: 'Netflix', shelf: 'art/netflix.png', tmdb: 8, style: 'carousel' },
    // TMDB lists Prime Video as 9 in the US and 119 elsewhere: either one.
    { id: 'amazon', name: 'Prime Video', shelf: 'art/amazon.png', tmdb: '9|119', style: 'row' },
    { id: 'com.disney.disneyplus-prod', name: 'Disney+', shelf: 'art/com.disney.disneyplus-prod.png', tmdb: 337, style: 'carousel' },
    { id: 'hulu', name: 'Hulu', shelf: 'art/hulu.png', tmdb: 15, style: 'row' },
    { id: 'com.apple.appletv', name: 'Apple TV', shelf: 'art/com.apple.appletv.png', tmdb: 350, style: 'carousel' },
    { id: 'youtube.leanback.v4', name: 'YouTube', shelf: 'art/youtube.leanback.v4.png' },
    { id: 'com.wbd.stream', name: 'Max', shelf: 'art/com.wbd.stream.jpg' },
    { id: 'com.peacock.tv', name: 'Peacock', shelf: 'art/com.peacock.tv.jpg' },
    { id: 'com.apple.applemusic', name: 'Music', shelf: 'art/com.apple.applemusic.png' },
    { id: 'com.microsoft.xbox', name: 'Xbox', shelf: 'art/com.microsoft.xbox.png' },
    { id: APP_STORE_ID, name: 'App Store' },
    { id: 'org.webosbrew.hbchannel', name: 'Homebrew' },
    // Built into ATLauncher, not a webOS app: opens the Settings screen.
    // With SF Pro installed its tile is drawn with the SF Symbol `glyph` (gear) instead of the picture.
    { id: SETTINGS_ID, name: 'Settings', tile: 'icons/atlauncher.settings.png', glyph: 'system', shelf: ['#6e6e73', '#1c1c1e'], builtin: true }
];

var RENAMED = { 'com.webos.app.tinybrowser': 'com.webos.app.browser' };

function movable(app) { return !!app && !app.gap; }
// Streaming apps matched by their name (their webOS ids vary by country), for TMDB shows: name pattern -> provider.
var BY_TITLE = [
    { match: /^(jio ?hotstar|disney\+? ?hotstar|hotstar)$/i, tmdb: 2336, style: 'row' },
    { match: /^zee ?5$/i, tmdb: 232, style: 'row' },
    { match: /^sony ?liv$/i, tmdb: 237, style: 'row' }
];
function byTitle(id, title) {
    var name = String(title || '').trim();
    for (var i = 0; i < BY_TITLE.length; i++)
        if (BY_TITLE[i].match.test(name)) return { id: id, tmdb: BY_TITLE[i].tmdb, style: BY_TITLE[i].style };
    return { id: id };
}
// The apps TMDB shows are fetched for: the known ones, and installed ones matched by name.
function tmdbApps(installedApps) {
    var out = KNOWN.filter(function (a) { return a.tmdb; });
    (installedApps || []).forEach(function (a) { if (a.tmdb && !knownApp(a.id)) out.push({ id: a.id, tmdb: a.tmdb, style: a.style }); });
    return out;
}
function knownApp(id) { for (var i = 0; i < KNOWN.length; i++) if (KNOWN[i].id === id) return KNOWN[i]; return null; }
function dataUrl(path) { return 'file://' + DATA_DIR + '/' + path; }

/* An app as the Home Screen draws it: the catalog entry (if any) plus what the TV says about it. `tile` is a
   full-bleed 5:3 picture; otherwise `icon` (the app's own icon) is drawn on `color`. `shelf` is a splash picture
   or a [from, to] gradient. */
function withArt(base, info, opts) {
    var app = {};
    for (var k in base) app[k] = base[k];
    info = info || {};
    opts = opts || {};
    if (!app.name) app.name = info.title || app.id;
    // Built-in files can be replaced in place. Refresh their Qt image-cache keys on request.
    var revision = opts.iconRevision ? '?rev=' + opts.iconRevision : '';
    if (info.customIcon) {
        app.tile = dataUrl(info.customIcon);
        app.tileSource = 'Custom';
    } else if (opts.storeIcons && info.storeTile && (opts.storeOff || []).indexOf(app.id) < 0) {
        app.tile = dataUrl(info.storeTile);
        app.tileSource = 'App Store';
    } else if (app.tile) {
        app.tile += revision;
        app.tileSource = 'Built-in';
    }
    if (!app.tile && info.tileIcon) app.icon = dataUrl(info.tileIcon);
    app.color = info.iconColor || app.color || '#3a3c46';
    var layers = opts.layers && (opts.layers[base.id] || (base.id === SETTINGS_ID && opts.layers[OWN_ID]));
    if (info.customIcon && layers && Array.isArray(layers.planes) && layers.planes.length >= 2) {
        app.planes = layers.planes.map(function (path) { return dataUrl(path) + revision; });
        if (layers.mark && Array.isArray(layers.colors) && layers.colors.length === 2)
            app.brand = { colors: layers.colors, mark: dataUrl(layers.mark) + revision };
    }
    // The supplied Settings tile can also be used when its original planes are unavailable.
    if (app.id === SETTINGS_ID && opts.layers && !app.brand)
        app.brand = { colors: ['#202020', '#101011'],
                      mark: app.tile, flatMark: true };
    app.customShelf = !!info.customArt;
    if (info.customArt) app.shelf = dataUrl(info.customArt);
    else if (!app.shelf && info.tileBg) app.shelf = dataUrl(info.tileBg);
    if (!app.shelf) app.shelf = [app.color, '#0b0c0f'];
    return app;
}

/* Known apps that are installed, then other installed apps (new installs at the end), in the saved arrangement; the
   visible inputs share the app grid. store: { order, seen, hidden }. */
function arrange(installed, store, ownIds, opts) {
    opts = opts || {};
    var byId = {}, pool = [], sources = opts.sources || [], sourcePrefs = opts.sourcePrefs || {};
    var sourceIds = sources.map(function (d) { return d.id; });
    var savedOrder = (store.order || []).map(function (id) { return RENAMED[id] || id; });
    KNOWN.forEach(function (a) {
        var info = installed && installed[a.id];
        if (!a.builtin && installed && (!info || (info.visible === false && a.id !== APP_STORE_ID))) return;
        if (a.id === SETTINGS_ID && installed && installed[OWN_ID]) {
            info = { customIcon: installed[OWN_ID].customIcon };
        }
        var tile = withArt(a, info, opts);
        if (a.id === SETTINGS_ID && info && info.customIcon) delete tile.glyph;
        pool.push(tile);
    });
    if (installed) {
        store.seen = store.seen || {};
        Object.keys(installed).forEach(function (id) {
            var info = installed[id];
            var airplay = id === 'airplay';
            if (sourceIds.indexOf(id) >= 0 || id === ESCAPE_ID || (!info.visible && !airplay) || ownIds.indexOf(id) >= 0 || knownApp(id)) return;
            var base = byTitle(id, info.title);
            if (airplay) {
                // SAM's ordinary launch only starts the receiver. This endpoint opens its settings.
                base.open = 'luna://airplay.service/showAirplayPage';
                base.builtin = true;
                if (info.tileIcon) base.shelfIcon = dataUrl(info.tileIcon);
            }
            pool.push(withArt(base, info, opts));
        });
        pool.forEach(function (app) {
            if (app.id === SETTINGS_ID) return; // Local launcher action, outside the webOS inventory.
            // Keep LG's store in Apps. Artwork and TMDB presets do not override webOS classification.
            app.systemEntry = app.id !== APP_STORE_ID && (app.id === 'airplay' || !!installed[app.id].systemApp);
            if (store.seen[app.id]) return;
            var placed = savedOrder.indexOf(app.id) >= 0 || (opts.folders || []).some(function (folder) {
                return folder.members.indexOf(app.id) >= 0;
            });
            store.seen[app.id] = app.systemEntry && !placed ? 'hidden' : 'shown';
        });
    }
    sources.forEach(function (source) {
        var pref = sourcePrefs[source.id] || {};
        if (pref.mode === 'Off' || (pref.mode !== 'On' && !source.connected)) return;
        pool.push(withArt({ id: source.id, name: pref.name || source.label, builtin: true, input: true },
                          installed && installed[source.id], opts));
    });
    pool.forEach(function (a) { byId[a.id] = a; });
    var grouped = {};
    (opts.folders || []).forEach(function (folder) {
        var members = folder.members.map(function (id) { return byId[id]; }).filter(function (a) {
            return a && !a.input && !a.folder && !grouped[a.id] && !isHidden(a.id, store);
        });
        if (!members.length) return;
        members.forEach(function (a) { grouped[a.id] = true; });
        var tile = withArt({ id: folder.id, name: folder.name, folder: true, members: members, builtin: true }, null, opts);
        byId[tile.id] = tile;
        pool.push(tile);
    });
    var order = savedOrder.filter(function (id, i) { return byId[id] && savedOrder.indexOf(id) === i; });
    var all = order.map(function (id) { return byId[id]; }).concat(pool.filter(function (a) { return order.indexOf(a.id) < 0; }));
    return {
        candidates: all.filter(function (a) { return !a.input && !a.folder; }),
        apps: all.filter(function (a) { return !grouped[a.id] && (a.input || !isHidden(a.id, store)); })
    };
}

function isHidden(id, store) {
    return (store.hidden || []).indexOf(id) >= 0 || (store.seen && store.seen[id] === 'hidden');
}
