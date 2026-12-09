import assert from 'node:assert/strict';
import {execFileSync, spawn} from 'node:child_process';
import {closeSync, existsSync, mkdirSync, openSync, readdirSync, readFileSync, renameSync, unlinkSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {setTimeout as delay} from 'node:timers/promises';

const work = process.cwd();
const project = join(work, "player's project");
mkdirSync(project);
const file = name => join(project, name);
const write = (name, data) => writeFileSync(file(name), data);
const text = path => readFileSync(path, 'utf8');
const atomic = (name, data) => { write('.editor-save', data); renameSync(file('.editor-save'), file(name)); };
const cartHeader = 'pico-8 cartridge // http://www.pico-8.com\nversion 42\n__lua__\n';
const launches = join(work, 'launches');
const log = join(work, 'dev.log');
const otherWork = join(process.env.TMPDIR, 'phase8-dev.other-session');
mkdirSync(otherWork);
const otherCart = join(otherWork, 'game.p8');
const otherBody = cartHeader + 'print("other player")\n';
writeFileSync(otherCart, otherBody);
const events = () => text(launches).trimEnd().split('\n').filter(Boolean).map(line => JSON.parse(line));
const alive = pid => { try { process.kill(pid, 0); return true; } catch (e) { if (e.code !== 'ESRCH') throw e; return false; } };
function signal(pid, sig) { if (alive(pid)) process.kill(pid, sig); }
async function until(label, predicate) {
  const deadline = Date.now() + 20_000;
  do { if (predicate()) return; await delay(50); } while (Date.now() < deadline);
  throw new Error(`Timed out waiting for ${label}`);
}

let cli;
function start(...args) {
  writeFileSync(launches, '');
  const fd = openSync(log, 'w');
  // A dedicated process group lets the test send terminal Ctrl-C without
  // signaling itself, or a different session running the same executable.
  try { cli = spawn('phase8', ['dev', ...args], {cwd: project, detached: true,
    stdio: ['ignore', fd, fd], env: {...process.env, LAUNCH_LOG: launches}}); }
  finally { closeSync(fd); }
}
async function watch(label, predicate) {
  await until(label, () => {
    assert.ok(cli.exitCode === null && cli.signalCode === null, 'dev exited early');
    return predicate();
  });
}
async function launch(index, marker) {
  await watch(`launch ${index + 1}: ${marker}`, () => events().length > index && (index > 0 || /watching/i.test(text(log))));
  const list = events();
  assert.equal(list.length, index + 1, 'unexpected extra player launch');
  const current = list[index];
  assert.ok(current.cart.includes(marker), `player did not get ${marker}: ${current.cart}`);
  if (index) await watch('previous player to stop', () => !alive(list[index - 1].pid));
  assert.ok(alive(current.pid), 'new player exited');
  return current;
}
async function stop() {
  signal(-cli.pid, 'SIGINT');
  await until('session and owned players to stop', () => !alive(-cli.pid) && events().every(e => !alive(e.pid)));
  await until('temporary build artifacts to be removed', () => readdirSync(process.env.TMPDIR).length === 1);
  assert.equal(text(otherCart), otherBody, 'removed or modified unrelated session artifacts');
  for (const {path} of events()) {
    if (path !== file('native cart.p8')) assert.ok(!existsSync(path), `left player artifact ${path}`);
  }
  cli = undefined;
  assert.ok(alive(unrelated.pid), 'stopped an unrelated player');
  assert.equal(text(file('release.p8')), 'original output\n');
}

write('release.p8', 'original output\n');
const otherLog = join(work, 'other-launch');
const unrelated = spawn(process.env.FAKE08, [otherCart], {detached: true,
  stdio: 'ignore', env: {...process.env, LAUNCH_LOG: otherLog}});
try {
  await until('unrelated player', () => existsSync(otherLog));
  mkdirSync(file('../shared lib'));
  write('phase8.config.lua', 'return {entry="main.lua",output="release.p8",paths={"../shared lib"}}\n');
  const main = 'local m=require("dependency")\nprinth(m)\n';
  write('main.lua', main);
  write('../shared lib/dependency.lua', 'return "initial_dependency"\n');
  start('main.lua');
  const first = await launch(0, 'initial_dependency');
  const counts = execFileSync('shrinko8', [first.path, '--input-count', '--parsable-count', '--no-count-compress'], {encoding: 'utf8'});
  const [, tokens] = counts.match(/^count:input:tokens:(\d+)/m);
  await watch('compact build status', () => text(log).split('\n').includes(`Built main.lua  ${tokens}/8192 tokens`));
  assert.match(text(log), /^Watching [^/\n]+ \(Ctrl-C to stop\)$/m);
  assert.doesNotMatch(text(log), /phase8 dev: building/);
  assert.equal(text(file('release.p8')), 'original output\n');
  atomic('main.lua', main + 'printh("entry_changed",40000)\n');
  await launch(1, 'entry_changed');
  await watch('compiler warning with source location', () => /main\.lua:\d+:\d+:[^\n]*overflows/.test(text(log)));
  write('../shared lib/dependency.lua', 'return "dependency_changed"\n');
  const good = await launch(2, 'dependency_changed');

  // Deleting the required module causes a real compiler error. Restoring
  // only that module must trigger recovery; no touch of the entry is needed.
  unlinkSync(file('../shared lib/dependency.lua'));
  await watch('missing dependency diagnostic', () => /module not found: dependency/i.test(text(log)));
  assert.equal(events().length, 3, 'restarted on compiler error');
  assert.ok(alive(good.pid), 'compiler error killed last working player');
  assert.equal(text(good.path), good.cart, 'compiler error replaced the running cart');
  atomic('../shared lib/dependency.lua', 'return "restored_module"\n');
  await launch(3, 'restored_module');
  // Even non-code inputs can affect a project processor. Adding, editing and
  // deleting one must be visible without a simultaneous entry edit.
  write('palette.bin', 'red');
  await launch(4, 'restored_module');
  atomic('palette.bin', 'tan');
  await launch(5, 'restored_module');
  unlinkSync(file('palette.bin'));
  await launch(6, 'restored_module');
  await stop();

  // Standalone native shorthand would fail if sent through the Lua compiler.
  unlinkSync(file('phase8.config.lua'));
  const native = 'function _draw()\n x+=1\n ?"native_one"\nend\n';
  write('native.pico.lua', native);
  start('native.pico.lua');
  await launch(0, 'native_one');
  const updated = native.replace('native_one', 'native_two');
  atomic('native.pico.lua', updated);
  await launch(1, 'native_two');
  await stop();
  assert.equal(text(file('native.pico.lua')), updated);

  const assets = '__gfx__\n' + '1'.repeat(128) + '\n__gff__\n' + '02'.repeat(128) + '\n';
  const include = '../shared lib/native.lua';
  write(include, 'printh("text_cart")\n');
  const body = cartHeader + '#include ../shared lib/native.lua\n';
  write('native cart.p8', body + assets);
  start('native cart.p8');
  const initial = await launch(0, 'text_cart');
  assert.ok(initial.cart.endsWith(assets), 'lost original asset sections');
  const editedAssets = assets.replace('111', 'abc');
  atomic('native cart.p8', body + editedAssets);
  const edited = await launch(1, 'text_cart');
  assert.ok(edited.cart.endsWith(editedAssets), 'asset-only save not reflected in player cart');
  unlinkSync(file(include));
  await watch('failed include build', () => text(log).includes('build or launch failed'));
  assert.ok(alive(edited.pid), 'missing include stopped the working cart');
  write(include, 'printh("restored_include")\n');
  await launch(2, 'restored_include');
  await stop();
  assert.equal(text(file('native cart.p8')), body + editedAssets);
  console.log('dev CLI integration passed');
} catch (err) {
  if (existsSync(log)) process.stderr.write(text(log));
  throw err;
} finally {
  signal(unrelated.pid, 'SIGTERM');
  if (cli?.pid) {
    signal(-cli.pid, 'SIGTERM');
    try { await until('failed test session to stop', () => !alive(-cli.pid)); }
    finally {
      signal(-cli.pid, 'SIGKILL');
      for (const {pid} of events()) signal(pid, 'SIGKILL');
    }
  }
}
