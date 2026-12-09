#!/usr/bin/env node
import assert from 'node:assert/strict';
import {appendFileSync, readFileSync} from 'node:fs';
import {resolve} from 'node:path';

assert.equal(process.argv.length, 3, 'expected one cart path');
const path = resolve(process.argv[2]);
const cart = readFileSync(path, 'utf8');
assert.match(cart, /^__lua__$/m);
// Publish the cart and pid together, only once the player has actually read it.
appendFileSync(process.env.LAUNCH_LOG, JSON.stringify({pid: process.pid, path, cart}) + '\n');
setInterval(() => {}, 60_000);
