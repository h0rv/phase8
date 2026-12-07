/// <reference types="@typescript-to-lua/language-extensions" />
/** @noSelfInFile */

// PICO-8 0.2.7 cartridge globals. Reference: https://www.lexaloffle.com/dl/docs/pico-8_manual.html
// Release details: https://www.lexaloffle.com/dl/docs/pico-8_changelog.txt
// Copy into the cart project and include in tsconfig.files. Use lib: ["ES2015"] without DOM or host Lua types.
// The reference above is type-only and is shipped as a dependency of typescript-to-lua.
// Numbers are PICO-8 fixed point, not JavaScript doubles. Native index arguments are
// one-based unless the API specifies otherwise. TSTL adjusts TS array subscripts only.
// Destructure LuaMultiReturn calls directly. Use LuaIterable results in for...of loops.
// Implement optional hooks as global functions in a script (no import/export), e.g.
// function _draw(): void { cls(); }. Use _init, _draw and either _update or _update60.
// These names are not declared here: the console calls your functions, not vice versa.

// System. This is the cart API, not the interactive command prompt.
declare function load(filename: string, breadcrumb?: string, parameters?: string): void;
declare function ls(directory?: string): string[] | undefined;
declare function dir(directory?: string): string[] | undefined;
declare function run(parameters?: string): void;
declare function stop(message?: string): void;
declare function reset(): void;
declare function flip(): void;
declare function assert<T>(condition: T): Exclude<NonNullable<T>, false>;
declare function assert<T, M extends string>(condition: T, message: M): LuaMultiReturn<[Exclude<NonNullable<T>, false>, M]>;
declare function printh(value: unknown, filename?: string, overwrite?: boolean, desktop?: boolean): void;
declare function time(): number;
declare function t(): number;
declare function stat(id: 4 | 6): string;
declare function stat(id: 31 | 100): string | undefined;
declare function stat(id: 30 | 57 | 110 | 120 | 121): boolean;
declare function stat(id: 0 | 1 | 7 | 16 | 17 | 18 | 19 | 20 | 21 | 22 | 23 | 24 | 25 | 26 |
    32 | 33 | 34 | 36 | 38 | 39 | 46 | 47 | 48 | 49 | 50 | 51 | 52 | 53 | 54 | 55 | 56 |
    80 | 81 | 82 | 83 | 84 | 85 | 90 | 91 | 92 | 93 | 94 | 95): number;
declare function stat(id: number): number | string | boolean | undefined;
declare function extcmd(command: string, p1?: number | string, p2?: number): void;
declare function menuitem(index: number | undefined, label?: string,
    callback?: (this: void, buttons: number) => boolean | void): void;

// Graphics. Draw-state setters can return the previous state.
declare function camera(): LuaMultiReturn<[number, number]>;
declare function camera(x: number, y: number): LuaMultiReturn<[number, number]>;
declare function clip(): LuaMultiReturn<[number, number, number, number]>;
declare function clip(x: number, y: number, w: number, h: number, intersect?: boolean): LuaMultiReturn<[number, number, number, number]>;
declare function cursor(x?: number, y?: number, col?: number): LuaMultiReturn<[number, number, number]>;
declare function color(col?: number): number;
declare function cls(col?: number): void;
declare function pget(x: number, y: number): number;
declare function pset(x: number, y: number, col?: number): void;
declare function sget(x: number, y: number): number;
declare function sset(x: number, y: number, col?: number): void;
declare function fget(sprite: number): number;
declare function fget(sprite: number, flag: number): boolean;
declare function fset(sprite: number, flags: number): void;
declare function fset(sprite: number, flag: number, value: boolean): void;
declare function print(value: unknown, col?: number): LuaMultiReturn<[number, number]>;
declare function print(value: unknown, x: number, y: number, col?: number): LuaMultiReturn<[number, number]>;
declare function circ(x: number, y: number, radius?: number, col?: number): void;
declare function circfill(x: number, y: number, radius?: number, col?: number): void;
declare function oval(x0: number, y0: number, x1: number, y1: number, col?: number): void;
declare function ovalfill(x0: number, y0: number, x1: number, y1: number, col?: number): void;
declare function rect(x0: number, y0: number, x1: number, y1: number, col?: number): void;
declare function rectfill(x0: number, y0: number, x1: number, y1: number, col?: number): void;
declare function rrect(x: number, y: number, w: number, h: number, radius?: number, col?: number): void;
declare function rrectfill(x: number, y: number, w: number, h: number, radius?: number, col?: number): void;
declare function line(): void;
declare function line(x: number, y: number, col?: number): void;
declare function line(x0: number, y0: number, x1: number, y1: number, col?: number): void;
declare function pal(palette?: number): void;
declare function pal(from: number, to: number, palette?: number): number;
declare function pal(colors: Readonly<Record<number, number>>, palette?: number): void;
declare function palt(mask?: number): number;
declare function palt(col: number, transparent: boolean): boolean;
declare function fillp(pattern?: number): number;
declare function spr(sprite: number, x: number, y: number, w?: number, h?: number, flipX?: boolean, flipY?: boolean): void;
declare function sspr(sx: number, sy: number, sw: number, sh: number, dx: number, dy: number,
    dw?: number, dh?: number, flipX?: boolean, flipY?: boolean): void;

// Map, input, sound.
declare function map(tileX?: number, tileY?: number, x?: number, y?: number, w?: number, h?: number, layers?: number): void;
declare const mapdraw: typeof map;
declare function mget(x: number, y: number): number;
declare function mset(x: number, y: number, tile: number): void;
declare function tline(fractionBits: number): void;
declare function tline(x0: number, y0: number, x1: number, y1: number, mx: number, my: number,
    mdx?: number, mdy?: number, layers?: number): void;
declare function btn(): number;
declare function btn(button: number, player?: number): boolean;
declare function btnp(): number;
declare function btnp(button: number, player?: number): boolean;
// Playback returns the chosen channel. Stop/release commands need not start a sound.
declare function sfx(sound: number, channel?: number, offset?: number, length?: number): number | undefined;
declare function music(pattern: number, fadeMs?: number, channelMask?: number): void;

// RAM, ROM, persistent storage and GPIO.
declare function peek(address: number): number;
declare function peek(address: number, count: number): LuaMultiReturn<number[]>;
declare function peek2(address: number): number;
declare function peek2(address: number, count: number): LuaMultiReturn<number[]>;
declare function peek4(address: number): number;
declare function peek4(address: number, count: number): LuaMultiReturn<number[]>;
declare function poke(address: number, first: number, ...rest: number[]): void;
declare function poke2(address: number, first: number, ...rest: number[]): void;
declare function poke4(address: number, first: number, ...rest: number[]): void;
declare function memcpy(dest: number, source: number, length: number): void;
declare function memset(dest: number, byte: number, length: number): void;
declare function reload(): number;
declare function reload(dest: number, source: number, length: number, filename?: string): number;
declare function cstore(): number;
declare function cstore(dest: number, source: number, length: number, filename?: string): number;
declare function cartdata(id: string): boolean;
declare function dget(index: number): number;
declare function dset(index: number, value: number): void;
declare function serial(channel: number, address: number, length: number): number;
declare function serial(channel: 0xff, microseconds: number): void;

// Math. Angles are measured in turns; sin is negative at one quarter turn.
declare function max(x: number, y: number): number;
declare function min(x: number, y: number): number;
declare function mid(x: number, y: number, z: number): number;
declare function flr(x: number): number;
declare function ceil(x: number): number;
declare function cos(turns: number): number;
declare function sin(turns: number): number;
declare function atan2(dx: number, dy: number): number;
declare function sqrt(x: number): number;
declare function abs(x: number): number;
declare function sgn(x: number): -1 | 1;
declare function rnd(limit?: number): number;
declare function rnd<T>(items: readonly [T, ...T[]]): T;
declare function rnd<T>(items: readonly T[]): T | undefined;
declare function srand(seed: number): void;
declare function band(x: number, y: number): number;
declare function bor(x: number, y: number): number;
declare function bxor(x: number, y: number): number;
declare function bnot(x: number): number;
declare function shl(x: number, bits: number): number;
declare function shr(x: number, bits: number): number;
declare function lshr(x: number, bits: number): number;
declare function rotl(x: number, bits: number): number;
declare function rotr(x: number, bits: number): number;

// Strings. ord and sub take native (one-based) character positions.
declare function tostr(value?: unknown, flags?: number | boolean): string;
declare function tonum(value: number | boolean): number;
declare function tonum(value: unknown, flags: 4 | 5 | 6 | 7): number;
declare function tonum(value: unknown, flags?: number | boolean): number | undefined;
declare function chr(first: number, ...rest: number[]): string;
declare function ord(text: string, index?: number): number | undefined;
declare function ord(text: string, index: number, count: number): LuaMultiReturn<(number | undefined)[]>;
declare function sub(text: string, first: number, last?: number | boolean): string;
declare function split(text: string, separator: string | number | undefined, convertNumbers: false): string[];
declare function split(text: string, separator?: string | number, convertNumbers?: boolean): (string | number)[];
declare function type(value: unknown): "nil" | "boolean" | "number" | "string" | "table" | "function" | "thread" | "userdata";

// Dense arrays and Lua tables. pairs/ipairs return native keys, including one-based
// array indices. Write `for (const [k, v] of pairs(table))` to avoid boxing each pair.
declare function add<T>(items: T[], value: T, index?: number): T;
declare function del<T>(items: T[], value: T): T | undefined;
declare function deli<T>(items: T[], index?: number): T | undefined;
declare function count<T>(items: readonly T[], value?: T): number;
declare function all<T>(items: readonly T[]): LuaIterable<T>;
declare function foreach<T>(items: readonly T[], fn: (this: void, value: T) => void): void;
declare function pairs<T>(items: readonly T[]): LuaIterable<LuaMultiReturn<[number, T]>, readonly T[]>;
declare function pairs<T extends object>(table: T): LuaIterable<LuaMultiReturn<[keyof T, T[keyof T]]>, T>;
declare function ipairs<T>(items: readonly T[]): LuaIterable<LuaMultiReturn<[number, T]>, readonly T[]>;
declare function inext<T>(items: readonly T[], index?: number): LuaMultiReturn<[number, T] | [undefined]>;
declare function next<T>(items: readonly T[], index?: number): LuaMultiReturn<[number, T] | [undefined]>;
declare function next<T extends object>(table: T, key?: keyof T): LuaMultiReturn<[keyof T, T[keyof T]] | [undefined]>;
declare function pack<T extends unknown[]>(...args: T): T & { n: number };
declare function unpack<T extends unknown[]>(items: readonly [...T]): LuaMultiReturn<T>;
declare function unpack<T>(items: readonly T[], first: number, last?: number): LuaMultiReturn<T[]>;
declare function select(index: "#", ...args: unknown[]): number;
declare function select<T extends unknown[]>(index: number, ...args: T): LuaMultiReturn<T[number][]>;

// Metatables, raw access and coroutines. No general-purpose Lua standard library.
declare function setmetatable<T extends object>(table: T, meta: object | undefined): T;
declare function getmetatable(table: object): unknown;
declare function rawget<T extends object, K extends keyof T>(table: T, key: K): T[K] | undefined;
declare function rawget(table: object, key: unknown): unknown;
declare function rawset<T extends object>(table: T, key: unknown, value: unknown): T;
declare function rawequal(a: unknown, b: unknown): boolean;
declare function rawlen(value: object | string): number;
interface Pico8Coroutine { readonly __pico8Thread: unique symbol }
declare function cocreate<A extends unknown[]>(fn: (this: void, ...args: A) => unknown): Pico8Coroutine;
declare function coresume(thread: Pico8Coroutine, ...args: unknown[]): LuaMultiReturn<[true, ...unknown[]] | [false, string]>;
declare function costatus(thread: Pico8Coroutine): "running" | "suspended" | "normal" | "dead";
declare function trace(message?: string, skip?: number): string;
declare function trace(thread: Pico8Coroutine, message?: string, skip?: number): string;
// `yield` is reserved in strict TypeScript. This name emits a direct call to yield.
/** @customName yield */
declare function pico8Yield(...values: unknown[]): LuaMultiReturn<unknown[]>;
