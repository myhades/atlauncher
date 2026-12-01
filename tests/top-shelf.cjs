const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

function loadMethods(file, names, state) {
    const source = fs.readFileSync(path.join(__dirname, '../app', file), 'utf8');
    const context = vm.createContext(state);
    for (const name of names) {
        const start = source.indexOf('    function ' + name + '(');
        assert.notEqual(start, -1, name);
        const end = source.indexOf('\n    }', start) + 6;
        vm.runInContext(source.slice(start, end), context);
    }
    return context;
}

const apps = [{id:'movie', style:'carousel', tmdb:1}, {id:'brand'}, {id:'wall', style:'row', tmdb:2}];
const items = {movie:[{backdrop:'movie.jpg'}], wall:[{card:'wall.jpg'}]};
const movie = {appIndex:0, source:'movie.jpg', status:1};
const wall = {appIndex:2, source:'wall.jpg', status:1};
const scenes = [];
const timer = {running:false, restart(){this.running=true;}, stop(){this.running=false;}};
const home = loadMethods('Home.qml', ['itemsOf','firstPicture','pictureReady','armReveal','showReadyPicture','commitShelf','followFocus'], {
    apps, tmdbItems:items, cols:6, prefs:{}, firstPictures:{itemAt:i => [movie,null,wall][i]},
    Image:{Ready:1}, selected:0, shelfApp:0, appView:false, revealedId:'', page:0, card:0,
    shelfTimer:{...timer}, revealTimer:{...timer}, render(){scenes.push(home.revealedId);}
});
home.commitShelf();
assert.equal(scenes.at(-1),'movie');
home.selected=1; home.followFocus();
home.selected=2; home.followFocus();
assert.deepEqual(scenes,['movie']); // Neither focus movement commits a scene.
home.commitShelf();
assert.deepEqual(scenes,['movie','wall']);
movie.status=2; home.selected=0; home.commitShelf();
assert.equal(scenes.at(-1),''); // A URL in the catalogue is insufficient while decoding.
movie.status=1; home.selected=1; home.showReadyPicture(0);
assert.equal(home.revealedId,'');
home.selected=0; home.followFocus();
assert.equal(home.revealedId,'movie');
assert(!home.shelfTimer.running);
home.tmdbItems.movie=[{backdrop:'new.jpg'}]; home.armReveal();
assert.equal(home.revealedId,''); // An old ready image cannot satisfy a refreshed recommendation.
home.prefs.tmdbOff=true; home.armReveal();
assert(!home.revealTimer.running);

// Reuse the ready visible cards only while they still refer to the same recommendation.
const second = {source:'second.jpg',status:1};
const textures = loadMethods('Home.qml',['wallTexture'],{
    cols:6, Image:{Ready:1}, firstPictures:{itemAt:i => i===2 ? wall : null},
    wallPictures:{itemAt:i => i===4 || i===12 ? second : null}
});
assert.equal(textures.wallTexture(2,0,'wall.jpg'),wall);
assert.equal(textures.wallTexture(2,1,'second.jpg'),second);
assert.equal(textures.wallTexture(-1,1,'second.jpg'),second);
assert.equal(textures.wallTexture(2,1,'changed.jpg'),null);
assert.equal(textures.wallTexture(2,3,'second.jpg'),null);
second.status=2;
assert.equal(textures.wallTexture(2,1,'second.jpg'),null);

const back={ready:false,failed:false};
const source={key:'initial',appId:'a'};
const bg=loadMethods('Backdrop.qml',['discardPending','show','checkReady'],{
    queued:null,pending:null,back,front:{scene:source},shownScene:source,fade:{running:false},shown(){}
});
bg.show({key:'loading',appId:'b',src:'loading.jpg'});
assert.equal(bg.pending.appId,'b');
bg.discardPending();
back.ready=true; bg.checkReady(back);
assert.equal(bg.shownScene,source); // A departed app's late completion cannot replace the visible shelf.
back.ready=false; bg.fade.running=true; bg.show({key:'old'}); bg.show({key:'new'});
assert.equal(bg.queued.key,'new');
bg.show(source); assert.equal(bg.queued,null);
console.log('PASS: Dock dwell, ready and cold artwork, rapid reversal and obsolete scene loads');
