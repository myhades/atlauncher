const fs=require('fs'),vm=require('vm'),assert=require('assert');
const s=fs.readFileSync(require('path').join(__dirname, '../app/Home.qml'),'utf8');
function fn(n){let a=s.indexOf('function '+n+'('),b=s.indexOf('{',a),d=1,i=b+1;for(;d;i++){if(s[i]==='{')d++;if(s[i]==='}')d--;}return s.slice(a,i);}
const c={Cat:{SETTINGS_ID:"settings",ESCAPE_ID:"escape"}}; vm.createContext(c);
const main=fs.readFileSync(require('path').join(__dirname,'../app/main.qml'),'utf8');
assert(!/luna:\s*luna\s*(?:\n|$)/.test(main),'Home.luna must not bind to itself');
assert(/id:\s*lunaClient/.test(main)&&/luna:\s*lunaClient/.test(main));
let launched;
c.luna={call(uri,payload,done){launched={uri,payload};if(done)done({returnValue:true});}};
c.Store={set(){}};c.toast=()=>{};
vm.runInContext(fn('call'),c);vm.runInContext(fn('launch'),c);
c.launch({id:'netflix',name:'Netflix'});
assert.equal(launched.uri,'luna://com.webos.applicationManager/launch');
assert.equal(launched.payload.id,'netflix');
console.log('PASS: unambiguous QML service binding and launch dispatch');

const catalog=vm.createContext({});
vm.runInContext(fs.readFileSync(require('path').join(__dirname,'../app/Catalog.js'),'utf8').replace('.pragma library',''),catalog);
const airplayInfo={title:'AirPlay',visible:false,systemApp:true,tileIcon:'appicons/airplay.png'};
function airplayLayout(state, folders=[]) {
    return catalog.arrange({airplay:airplayInfo},state,[],{folders});
}
assert.equal(catalog.knownApp('airplay'),null);
assert(!catalog.arrange({}, {}, [], {}).candidates.some(app=>app.id==='airplay'));
const fresh=airplayLayout({});
const receiver=fresh.candidates.find(app=>app.id==='airplay');
assert(receiver.systemEntry && !fresh.apps.some(app=>app.id==='airplay'));
assert.equal(receiver.shelfIcon,catalog.dataUrl(airplayInfo.tileIcon));
assert(airplayLayout({order:['airplay']}).apps.some(app=>app.id==='airplay'));
assert(!airplayLayout({order:['airplay'],hidden:['airplay']}).apps.some(app=>app.id==='airplay'));
assert(airplayLayout({},[{id:'folder',name:'TV',members:['airplay']}]).apps.some(app=>app.folder && app.members[0].id==='airplay'));
c.launch(receiver);
assert.equal(launched.uri,'luna://airplay.service/showAirplayPage');

c.onTv = true;
c.prefs = {};
vm.runInContext(fn('openTvSettings'), c);
c.openSettings = () => { launched = {local: true}; };
c.launch({id: 'settings'});
assert.equal(launched.payload.id, 'com.palm.app.settings');
c.prefs.settingsDestination = 'Quick Settings';
c.launch({id: 'settings'});
assert.equal(launched.uri, 'luna://com.webos.applicationManager/launch');
assert.equal(launched.payload.id, 'com.webos.app.quicksettings');
c.prefs.settingsDestination = 'Launcher Settings';
c.launch({id: 'settings'});
assert.equal(launched.local, true);

Object.assign(c, {mode: 'shelf', style: 'carousel', apps: [{id: 'netflix'}],
    shelfApp: 0, pill: 0, carouselFull: true, filmTurning: false, filmDetails: false, pagerIdle: {arm() {}},
    pressTarget: '', pressTimer: {restart() {}}});
vm.runInContext(fn('press'), c);
c.shownScene = {appId: 'amazon', item: {name: 'Old title'}};
c.press();
assert.equal(c.pressTarget, '');
c.shownScene = {appId: 'netflix', item: {name: 'Visible title'}};
c.filmTurning = true;
c.press();
assert.equal(c.filmDetails, false);
c.filmTurning = false;
c.press();
assert.equal(c.filmDetails, true);
assert.equal(c.pressTimer.app, undefined);
c.pill = 1;
c.press();
assert.equal(c.pressTarget, 'info');
assert.equal(c.pressTimer.app.id, 'netflix');
c.pill = 0;
c.press();
assert.equal(c.pressTarget, 'play');
assert.equal(c.pressTimer.app.id, 'netflix');
console.log('PASS: settings destinations and displayed title actions');
