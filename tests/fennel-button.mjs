// Run with `node tests/fennel-button.mjs` and fennel-ls on PATH.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const work = mkdtempSync(join(tmpdir(), 'phase8-fennel-button-'));
const options = { cwd: work, env: { ...process.env, XDG_DATA_HOME: work }, encoding: 'utf8', timeout: 10000 };
const rootUri = pathToFileURL(work).href;
const uri = `${rootUri}/main.fnl`;
const text = '(btn button.)';
const names = ['down', 'left', 'o', 'right', 'up', 'x'];
try {
  const docsets = join(work, 'fennel-ls', 'docsets');
  mkdirSync(docsets, { recursive: true });
  copyFileSync(new URL('../bindings/fennel/phase8.lua', import.meta.url), join(docsets, 'phase8.lua'));
  for (const globals of ['btn', 'btn button']) {
    writeFileSync(join(work, 'flsproject.fnl'), `{:libraries {:phase8 true} :extra-globals "${globals}"}`);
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
    const labels = (completion.items ?? completion).map(item => item.label).filter(label => label.startsWith('button.'));
    assert.deepEqual(labels.sort(), names.map(name => `button.${name}`), globals);
  }
} finally {
  rmSync(work, { recursive: true, force: true });
}
