const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const source = fs.readFileSync(path.join(__dirname, '../app/NavigationFeedback.qml'), 'utf8');
const events = [];
let now = 1000;
const ctx = vm.createContext({
    previous: null, lastFocus: 0, film: -1, route: '', selection: 'tile0', focusX: 0.5,
    focusCue: 'focus_change_app_icon', silent: false, Date: {now: () => now},
    player: {play: (...args) => events.push(args)}
});
for (const name of ['focusSound', 'settle']) {
    const start = source.indexOf('    function ' + name + '(');
    assert.notEqual(start, -1);
    vm.runInContext(source.slice(start, source.indexOf('\n    }', start) + 6), ctx);
}

const icon = ctx.focusCue;
ctx.settle();
assert.equal(events.length, 0);
ctx.selection = 'tile1'; ctx.settle();
assert.deepEqual(events.at(-1), [icon, 1, 1]);
now += 60; ctx.focusX = 0; ctx.selection = 'tile2'; ctx.settle();
const [, left, right] = events.at(-1);
assert.ok(left < 1 && left > right && right > 0);
now += 20; ctx.selection = 'tile3'; ctx.settle();
assert.equal(events.length, 2);
now += 480; ctx.focusX = 1; ctx.selection = 'tile4'; ctx.settle();
assert.equal(events.at(-1)[2], 1);
assert.ok(events.at(-1)[1] < 1);
ctx.route = '/menu'; ctx.selection = 'row0'; ctx.settle();
assert.deepEqual(events.at(-1), ['navigation_push', 1, 1]);
ctx.route = ''; ctx.selection = 'tile4'; ctx.settle();
assert.deepEqual(events.at(-1), ['navigation_pop', 1, 1]);
ctx.silent = true; ctx.selection = 'tile5'; ctx.settle();
ctx.silent = false; ctx.settle();
assert.equal(events.length, 5);
console.log('PASS: focus onset spacing, velocity gain, stereo balance, menu priority and silent restoration');
