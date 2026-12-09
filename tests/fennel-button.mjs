// Run with `node tests/fennel-button.mjs` and fennel-ls on PATH.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, rmSync, symlinkSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const work = mkdtempSync(join(tmpdir(), 'phase8-fennel-button-'));
const bin = join(work, 'bin');
const options = { cwd: work, env: { ...process.env, XDG_DATA_HOME: work, PATH: `${bin}:${process.env.PATH}` }, encoding: 'utf8', timeout: 10000 };
const rootUri = pathToFileURL(work).href;
const uri = `${rootUri}/main.fnl`;
const cases = [
  ['button', '(btn button.)', ['down', 'left', 'o', 'right', 'up', 'x']],
  ['screen', '(printh screen.)', ['height', 'width']],
  ['palette', '(color palette.)', ['black', 'dark_blue', 'dark_purple', 'dark_green', 'brown', 'dark_gray', 'light_gray', 'white',
    'red', 'orange', 'yellow', 'green', 'blue', 'lavender', 'pink', 'peach']],
];
try {
  mkdirSync(bin);
  for (const [name, path] of Object.entries({phase8: 'dist/phase8.lua', 'phase8-run': 'bin/phase8-run', 'phase8-project': 'scripts/phase8-project'})) {
    symlinkSync(new URL(`../${path}`, import.meta.url), join(bin, name));
  }
  for (const args of [['init', 'fennel'], ['editor']]) {
    const setup = spawnSync('phase8', args, options);
    assert.equal(setup.status, 0, setup.stderr);
  }
  for (const [namespace, text, names] of cases) {
    const messages = [
      { id: 1, method: 'initialize', params: { processId: null, rootUri, capabilities: {}, workspaceFolders: [{ uri: rootUri, name: 'game' }] } },
      { method: 'initialized', params: {} },
      { method: 'textDocument/didOpen', params: { textDocument: { uri, languageId: 'fennel', version: 1, text } } },
      { id: 2, method: 'textDocument/completion', params: { textDocument: { uri }, position: { line: 0, character: text.indexOf(')') } } },
      { id: 3, method: 'shutdown', params: {} },
      { method: 'exit', params: {} },
    ];
    const input = messages.map(message => {
      const body = JSON.stringify({ jsonrpc: '2.0', ...message });
      return `Content-Length: ${Buffer.byteLength(body)}\r\n\r\n${body}`;
    }).join('');
    const server = spawnSync('fennel-ls', ['--server'], { ...options, input });
    assert.equal(server.status, 0, server.error?.message ?? server.stderr);
    const replies = server.stdout.split(/Content-Length: \d+\r\n\r\n/).filter(Boolean).map(JSON.parse);
    const completion = replies.find(reply => reply.id === 2).result;
    const labels = (completion.items ?? completion).map(item => item.label).filter(label => label.startsWith(`${namespace}.`));
    assert.deepEqual(labels.sort(), names.map(name => `${namespace}.${name}`).sort());
  }
} finally {
  rmSync(work, { recursive: true, force: true });
}
