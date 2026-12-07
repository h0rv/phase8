-- PICO-8 0.2.7 cartridge globals for Teal 0.24.8.
-- https://www.lexaloffle.com/dl/docs/pico-8_manual.html (sections 5 and 6)
-- https://www.lexaloffle.com/dl/docs/pico-8_changelog.txt (aliases and additions)
-- Put this file beside main.tl and select the module name, not a filename:
--   tl --global-env-def pico8 check main.tl
--   tl --global-env-def pico8 gen --gen-target 5.3 --gen-compat off main.tl -o main.lua
-- Or use tlconfig.lua: return { global_env_def = "pico8" }
-- Do not require this file. The console supplies these functions at runtime.
-- Remove any inline global declarations for the same names from your cart.
-- Define _init, _update (or _update60), and _draw yourself when needed.
-- Coordinates and bit operations accept fixed point numbers, not just integers.
-- As elsewhere in Teal, a value of any type can also be nil.

-- Forward declarations let a cart define its optional hooks with ordinary
-- `function _draw()` syntax. PICO-8 calls them only if the cart defines them.
global _init: function()
global _update: function()
global _update60: function()
global _draw: function()

-- Teal already types assert, type, pairs, ipairs, next, select, rawget, rawset,
-- rawlen, rawequal, getmetatable and setmetatable. It also defines print and
-- load as Lua functions. PICO-8 print returns the rightmost x; load starts a
-- cart rather than compiling Lua. For their exact types use a local cast:
--   local draw_text = print as Pico8Print
--   local load_cart = load as Pico8Load
-- Other Lua library functions visible to tl need not exist on PICO-8.
global type Pico8Print = function(value: any, x_or_col?: number, y?: number, col?: number): number
global type Pico8Load = function(filename: string, breadcrumb?: string, param_str?: string)

-- Teal supports overloads on record fields. These records exist only in the
-- checker; the exported names below refer to bare PICO-8 globals, not a table.
local record Overloads
   button: function(): integer
   button: function(button: number, player?: number): boolean
   fget: function(sprite: number): integer
   fget: function(sprite: number, flag: number): boolean
   fset: function(sprite: number, flags: number)
   fset: function(sprite: number, flag: number, enabled: boolean)
   line: function()
   line: function(x: number, y: number, col?: number)
   line: function(x0: number, y0: number, x1: number, y1: number, col?: number)
   pal: function(palette?: number)
   pal: function(src: number, dst: number, palette?: number): integer
   pal: function(mapping: {number:number}, palette?: number)
   palt: function(mask?: number): integer
   palt: function(col: number, transparent: boolean): boolean
   rnd: function(limit?: number): number
   rnd: function<T>(items: {T}): T
   tline: function(fraction_bits: number)
   tline: function(x0: number, y0: number, x1: number, y1: number, mx: number, my: number, mdx?: number, mdy?: number, layers?: number)
   menuitem: function(index: number, label?: string, callback?: function(buttons: integer))
   menuitem: function(index: number, label: string, callback: function(buttons: integer): boolean)
   trace: function(message?: string, skip?: number): string
   trace: function(co: thread, message?: string, skip?: number): string
end

-- System. ls (also dir) lists local carts and folders, or returns nil on the BBS.
global ls: function(directory?: string): {string}
global dir = ls
global run: function(param_str?: string)
global stop: function(message?: string)
-- Reset draw and hardware state, or present a frame in a manual game loop.
global reset: function()
global flip: function()
global printh: function(value: any, filename?: string, overwrite?: boolean, save_to_desktop?: boolean)
-- Game time in seconds. The value stays constant throughout an update.
global time: function(): number
global t = time
-- The status selector determines the return type (e.g. CPU, clipboard, key state).
global stat: function(selector: number): any
global extcmd: function(command: string, p1?: number | string, p2?: number)
global trace = Overloads.trace

-- Graphics. Screen and sprite sheet coordinates are pixels. State setters
-- such as camera and cursor return the old state so callers can restore it.
global camera: function(x?: number, y?: number): number, number
global clip: function(x?: number, y?: number, w?: number, h?: number, intersect?: boolean): number, number, number, number
global cls: function(col?: number)
global color: function(col?: number): integer
global cursor: function(x?: number, y?: number, col?: number): number, number, integer
global pget: function(x: number, y: number): integer
global pset: function(x: number, y: number, col?: number)
global sget: function(x: number, y: number): integer
global sset: function(x: number, y: number, col?: number)
-- Read or write all eight sprite flags together, or one flag as a boolean.
global fget = Overloads.fget
global fset = Overloads.fset
-- Shapes use the current colour when col is omitted. rect and oval take
-- opposite corners; the rounded rectangle functions take width and height.
global circ: function(x: number, y: number, radius?: number, col?: number)
global circfill: function(x: number, y: number, radius?: number, col?: number)
global oval: function(x0: number, y0: number, x1: number, y1: number, col?: number)
global ovalfill = oval
global rect: function(x0: number, y0: number, x1: number, y1: number, col?: number)
global rectfill = rect
global rrect: function(x: number, y: number, w: number, h: number, radius?: number, col?: number)
global rrectfill = rrect
-- line() resets the endpoint; line(x,y[,col]) continues from the last endpoint.
global line = Overloads.line
-- Set the draw, display or secondary palette, transparency, or 4x4 fill pattern.
global pal = Overloads.pal
global palt = Overloads.palt
global fillp: function(pattern?: number): number
-- spr sizes are in sprites; sspr takes source and destination sizes in pixels.
global spr: function(sprite: number, x: number, y: number, w?: number, h?: number, flip_x?: boolean, flip_y?: boolean)
global sspr: function(sx: number, sy: number, sw: number, sh: number, dx: number, dy: number, dw?: number, dh?: number, flip_x?: boolean, flip_y?: boolean)

-- Tables. Array helpers expect consecutive indices starting at one. del removes
-- the first matching value; deli removes by index (the last item by default).
global add: function<T>(items: {T}, value: T, index?: number): T
global del: function<T>(items: {T}, value: T): T
global deli: function<T>(items: {T}, index?: number): T
global count: function<T>(items: {T}, value?: T): integer
global all: function<T>(items: {T}): function(): T
global foreach: function<T>(items: {T}, visit: function(T))
global inext: function<T>(items: {T}, index?: integer): integer, T
-- pack preserves the argument count in .n, including trailing nils.
local record Packed
   {any}
   n: integer
end
global pack: function(...: any): Packed
global unpack: function<T>(items: {T}, first?: number, last?: number): T...

-- Input. No arguments returns the mask for players 0 and 1. A button index
-- tests one button. btnp reports new presses and repeats while held.
global btn = Overloads.button
global btnp = Overloads.button
-- Audio. Negative effect IDs stop or release a loop. A negative pattern stops
-- music. Fades are in milliseconds. In 0.2.7 sfx returns the chosen channel.
global sfx: function(effect: number, channel?: number, offset?: number, length?: number): integer
global music: function(pattern: number, fade_ms?: number, channel_mask?: number)

-- Map. The source is in tiles and the destination in pixels. The optional
-- layer mask selects sprites by flag. tline(bits) sets sampling precision.
global mget: function(tile_x: number, tile_y: number): integer
global mset: function(tile_x: number, tile_y: number, tile: number)
global map: function(tile_x?: number, tile_y?: number, sx?: number, sy?: number, tile_w?: number, tile_h?: number, layers?: number)
global mapdraw = map
global tline = Overloads.tline

-- Memory. peek reads bytes, peek2 reads words, and peek4 reads fixed point
-- values. A count requests multiple Lua results. poke writes consecutive values.
global peek: function(address: number, count?: number): integer...
global peek2 = peek
global peek4: function(address: number, count?: number): number...
global poke: function(address: number, value: number, ...: number)
global poke2 = poke
global poke4 = poke
global memcpy: function(dest: number, src: number, length: number)
global memset: function(dest: number, byte: number, length: number)
-- reload copies cart data into RAM; cstore copies RAM back into cart data.
global reload: function(dest?: number, src?: number, length?: number, filename?: string)
global cstore = reload

-- Math. Angles are in turns; sin is inverted for screen coordinates. sgn(0)
-- is 1. rnd takes an exclusive numeric limit or picks an element from an array.
global abs: function(x: number): number
global atan2: function(dx: number, dy: number): number
global ceil: function(x: number): integer
global cos: function(turns: number): number
global flr: function(x: number): integer
global max: function(x: number, y: number): number
global mid: function(x: number, y: number, z: number): number
global min: function(x: number, y: number): number
global rnd = Overloads.rnd
global sgn: function(x: number): integer
global sin: function(turns: number): number
global sqrt: function(x: number): number
global srand: function(seed: number)
-- Bitwise functions operate on all 32 bits of a fixed point number. shr keeps
-- the sign bit and lshr shifts in zero bits. rotl and rotr rotate all bits.
global band: function(x: number, y: number): number
global bor = band
global bxor = band
global bnot: function(x: number): number
global shl: function(x: number, bits: number): number
global shr = shl
global lshr = shl
global rotl = shl
global rotr = shl

-- Menu. Slots 1 through 5 can be set or removed. The callback receives a
-- button mask. Returning true keeps the menu open; no result closes it.
global menuitem = Overloads.menuitem
-- Strings. ord and chr use P8SCII bytes. sub uses inclusive indices. A
-- nonnumeric third argument to sub selects a single character.
global tostr: function(value?: any, format_flags?: number | boolean): string
global tonum: function(value: any, format_flags?: number): number
global chr: function(code: number, ...: number): string
global ord: function(text: string, index?: number, count?: number): integer...
global sub: function(text: string, first: number, last?: any): string
-- A numeric separator gives a fixed field width. By default numeric fields
-- become numbers, empty fields stay empty strings, and the separator is comma.
global split: function(text: string, separator?: string | number, convert_numbers?: boolean): {string | number}

-- Persistent data. Call cartdata once to open 64 fixed point slots. Its result
-- indicates whether saved data existed. Slot numbers run from 0 through 63.
global cartdata: function(id: string): boolean
global dget: function(index: number): number
global dset: function(index: number, value: number)
-- GPIO or host byte streams. Returns bytes transferred, including partial bytes.
global serial: function(channel: number, address: number, length: number): number
-- Coroutines. coresume returns success followed by results or an error message.
global cocreate: function(body: function): thread
global coresume: function(co: thread, ...: any): boolean, any...
global costatus: function(co: thread): string
global yield: function(...: any): any...
