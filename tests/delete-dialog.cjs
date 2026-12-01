const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

function methods(file, names, runtime) {
    const source = fs.readFileSync(path.join(__dirname, '../app', file), 'utf8');
    for (const name of names) {
        const start = source.indexOf('    function ' + name + '(');
        assert.notEqual(start, -1);
        const end = source.indexOf('\n    }', start) + 6;
        vm.runInContext(source.slice(start, end), runtime);
    }
}

const removed = [];
const settle = {
    running: false,
    start() { this.running = true; },
    stop() { this.running = false; }
};
const dialog = vm.createContext({ settle, shown: false, confirmed(app) { removed.push(app.id); } });
methods('DeleteDialog.qml', ['prepare', 'present', 'dismiss'], dialog);

const app = { id: 'test-player', name: 'Player' };
const Qt = { Key_Left: 1, Key_Right: 2 };
const home = vm.createContext({
    Qt, okDown: false, deleteDialog: dialog, appMenu: { rows: [{ id: 'delete' }], index: 0, visible: true },
    folderMenu: { shown: false }, menuApp: app, touchEditTimer() {}, okGap: {running: false},
    isOk: key => key === 5, isBack: key => key === 6
});
methods('Home.qml', ['menuActivate', 'closeMenu', 'keyDown'], home);
home.menuActivate();
dialog.active = true;
assert.equal(home.menuApp, null);
assert.equal(settle.running, false);
assert.equal(dialog.choice, 0);
home.keyDown(Qt.Key_Right, false); // The context menu is still disappearing.
home.keyDown(5, true);
assert.equal(dialog.choice, 0);
dialog.present();
assert(settle.running);
home.keyDown(6, false); // Cancel the handoff itself.
assert.equal(dialog.pendingApp, null);
assert(!settle.running);
dialog.present();
assert(!settle.running);

function open() {
    dialog.prepare(app);
    dialog.present();
    settle.stop();
    dialog.shown = true;
    home.okSuppress = false;
}
open();
home.keyDown(5, false); // Default action is Cancel.
assert.deepEqual(removed, []);
open();
home.keyDown(Qt.Key_Right, false);
home.keyDown(5, true); // A held OK cannot uninstall.
assert.deepEqual(removed, []);
home.keyDown(Qt.Key_Left, false);
home.keyDown(5, false);
assert.deepEqual(removed, []);
open();
home.keyDown(Qt.Key_Right, false);
home.keyDown(5, false);
home.keyDown(5, true);
assert.deepEqual(removed, ['test-player']);
console.log('PASS: modal handoff, cancel, navigation and single explicit delete');
