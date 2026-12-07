-- PICO-8 0.2.7 cartridge globals. Load as luau-lsp definitions, not as a module.
-- Original type declarations based on the API in https://www.lexaloffle.com/dl/docs/pico-8_manual.html
-- Historical aliases and additional call forms: https://www.lexaloffle.com/dl/docs/pico-8_changelog.txt
-- The other entries in bindings/api.txt come from standard Luau: assert, getmetatable,
-- ipairs, next, pairs, rawequal, rawget, rawset, select, setmetatable, type, unpack.
-- Hooks such as _draw are defined by the cart. This file does not remove Luau-only globals.

-- Drawing state, pixels and text
declare clip: (() -> (number, number, number, number)) & ((x: number, y: number, width: number, height: number, intersect: boolean?) -> (number, number, number, number))
declare function cls(color: number?): ()
declare camera: (() -> (number, number)) & ((x: number, y: number) -> (number, number))
declare function cursor(x: number?, y: number?, color: number?): (number, number, number)
declare function color(index: number?): number
declare function pset(x: number, y: number, color: number?): ()
declare function pget(x: number, y: number): number
declare print: ((value: unknown?, color: number?) -> number) & ((value: unknown, x: number, y: number, color: number?) -> number)
declare function fillp(pattern: number?): number
declare pal: ((palette: number?) -> ()) & ((source: number, target: number, palette: number?) -> number) & ((mapping: {number}, palette: number?) -> ())
declare palt: ((mask: number?) -> number) & ((color: number, transparent: boolean) -> boolean)

-- Shapes
declare line: ((color: number?) -> ()) & ((x: number, y: number, color: number?) -> ()) & ((x0: number, y0: number, x1: number, y1: number, color: number?) -> ())
declare function circ(x: number, y: number, radius: number?, color: number?): ()
declare function circfill(x: number, y: number, radius: number?, color: number?): ()
declare function oval(x0: number, y0: number, x1: number, y1: number, color: number?): ()
declare function ovalfill(x0: number, y0: number, x1: number, y1: number, color: number?): ()
declare function rect(x0: number, y0: number, x1: number, y1: number, color: number?): ()
declare function rectfill(x0: number, y0: number, x1: number, y1: number, color: number?): ()
declare function rrect(x: number, y: number, width: number, height: number, radius: number?, color: number?): ()
declare function rrectfill(x: number, y: number, width: number, height: number, radius: number?, color: number?): ()

-- Sprite sheet and tile map
declare function sget(x: number, y: number): number
declare function sset(x: number, y: number, color: number?): ()
declare fget: ((sprite: number) -> number) & ((sprite: number, flag: number) -> boolean)
declare fset: ((sprite: number, mask: number) -> ()) & ((sprite: number, flag: number, enabled: boolean) -> ())
declare function spr(sprite: number, x: number, y: number, width: number?, height: number?, flipX: boolean?, flipY: boolean?): ()
declare function sspr(sx: number, sy: number, sw: number, sh: number, dx: number, dy: number, dw: number?, dh: number?, flipX: boolean?, flipY: boolean?): ()
declare function mget(x: number, y: number): number
declare function mset(x: number, y: number, sprite: number): ()
declare function map(tileX: number?, tileY: number?, x: number?, y: number?, width: number?, height: number?, layers: number?): ()
declare mapdraw: typeof(map)
declare tline: ((fractionBits: number) -> ()) & ((x0: number, y0: number, x1: number, y1: number, mapX: number, mapY: number, dx: number?, dy: number?, layers: number?) -> ())

-- Input and sound
declare btn: (() -> number) & ((button: number, player: number?) -> boolean)
declare btnp: (() -> number) & ((button: number, player: number?) -> boolean)
declare function sfx(effect: number, channel: number?, offset: number?, length: number?): ()
declare function music(pattern: number, fade: number?, channels: number?): ()

-- Arrays and iteration
declare function add<T>(list: {T}, item: T, index: number?): T
declare function del<T>(list: {T}, item: T): T?
declare function deli<T>(list: {T}, index: number?): T?
declare function count<T>(list: {T}, item: T?): number
declare function all<T>(list: {T}): () -> T?
declare function foreach<T>(list: {T}, visit: (T) -> ()): ()

declare function inext<T>(list: {T}, index: number?): (number?, T)
-- A packed list may contain unrelated types and nil holes.
declare function pack(...: unknown): { [number]: unknown, n: number }
declare function rawlen(value: string | {}): number

-- Math and bit operations. Luau number stands in for PICO-8 fixed point.
declare function abs(x: number): number
declare function sgn(x: number): number
declare function flr(x: number): number
declare function ceil(x: number): number
declare function sqrt(x: number): number
declare function sin(turns: number): number
declare function cos(turns: number): number
declare function atan2(dx: number, dy: number): number
declare function min(a: number, b: number): number
declare function max(a: number, b: number): number
declare function mid(a: number, b: number, c: number): number
declare rnd: ((limit: number?) -> number) & (<T>(choices: {T}) -> T?)
declare function srand(seed: number): ()
declare function band(a: number, b: number): number
declare function bor(a: number, b: number): number
declare function bxor(a: number, b: number): number
declare function bnot(x: number): number
declare function shl(x: number, bits: number): number
declare function shr(x: number, bits: number): number
declare function lshr(x: number, bits: number): number
declare function rotl(x: number, bits: number): number
declare function rotr(x: number, bits: number): number

-- Memory, persistent storage and serial I/O
declare peek: ((address: number) -> number) & ((address: number, count: number) -> ...number)
declare peek2: ((address: number) -> number) & ((address: number, count: number) -> ...number)
declare peek4: ((address: number) -> number) & ((address: number, count: number) -> ...number)
declare function poke(address: number, value: number, ...: number): ()
declare function poke2(address: number, value: number, ...: number): ()
declare function poke4(address: number, value: number, ...: number): ()
declare function memcpy(destination: number, source: number, bytes: number): ()
declare function memset(address: number, value: number, bytes: number): ()
declare function reload(destination: number?, source: number?, bytes: number?, filename: string?): ()
declare function cstore(destination: number?, source: number?, bytes: number?, filename: string?): ()
declare function cartdata(id: string): boolean
declare function dget(index: number): number
declare function dset(index: number, value: number): ()
declare function serial(channel: number, address: number, bytes: number?): number

-- Strings and conversion
declare function tostr(value: unknown?, flags: (number | boolean)?): string
declare function tonum(value: unknown, flags: number?): number?
declare function chr(...: number): string
declare ord: ((text: string, index: number?) -> number?) & ((text: string, index: number?, count: number) -> ...number?)
declare function sub(text: string, first: number, last: (number | boolean)?): string
declare split: ((text: string, separator: (string | number)?, convert: false) -> {string}) & ((text: string, separator: (string | number)?, convert: boolean?) -> {string | number})

-- System. A stat selector determines the result type at runtime.
declare function stat(selector: number): any
declare function t(): number
declare function time(): number
declare function flip(): ()
declare function reset(): ()
declare function run(parameters: string?): ()
declare function stop(message: unknown?): ()
declare function load(filename: string, breadcrumb: string?, parameters: string?): ()
declare function ls(directory: string?): {string}?
declare dir: typeof(ls)
declare trace: ((message: string?, skip: number?) -> string) & ((task: thread, message: string?, skip: number?) -> string)
declare function printh(value: unknown?, filename: string?, overwrite: boolean?, desktop: boolean?): ()
declare function extcmd(command: string, p1: unknown?, p2: unknown?): ()
declare function menuitem(slot: number, label: string?, callback: ((buttons: number) -> ...boolean)?): ()

-- A thread's suspended argument and result types are not tracked by Luau.
declare function cocreate<A..., R...>(body: (A...) -> R...): thread
declare function coresume(task: thread, ...: any): (boolean, ...any)
declare function costatus(task: thread): string
declare function yield(...: any): ...any
