global _init: function()
global _update: function()
global _update60: function()
global _draw: function()

global type Pico8Print = function(value: any, x_or_col?: number, y?: number, col?: number): number
global type Pico8Load = function(filename: string, breadcrumb?: string, param_str?: string)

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

global ls: function(directory?: string): {string}
global dir = ls
global run: function(param_str?: string)
global stop: function(message?: string)
global reset: function()
global flip: function()
global printh: function(value: any, filename?: string, overwrite?: boolean, save_to_desktop?: boolean)
global time: function(): number
global t = time
global stat: function(selector: number): any
global extcmd: function(command: string, p1?: number | string, p2?: number)
global trace = Overloads.trace

global camera: function(x?: number, y?: number): number, number
global clip: function(x?: number, y?: number, w?: number, h?: number, intersect?: boolean): number, number, number, number
global cls: function(col?: number)
global color: function(col?: number): integer
global cursor: function(x?: number, y?: number, col?: number): number, number, integer
global pget: function(x: number, y: number): integer
global pset: function(x: number, y: number, col?: number)
global sget: function(x: number, y: number): integer
global sset: function(x: number, y: number, col?: number)
global fget = Overloads.fget
global fset = Overloads.fset
global circ: function(x: number, y: number, radius?: number, col?: number)
global circfill: function(x: number, y: number, radius?: number, col?: number)
global oval: function(x0: number, y0: number, x1: number, y1: number, col?: number)
global ovalfill = oval
global rect: function(x0: number, y0: number, x1: number, y1: number, col?: number)
global rectfill = rect
global rrect: function(x: number, y: number, w: number, h: number, radius?: number, col?: number)
global rrectfill = rrect
global line = Overloads.line
global pal = Overloads.pal
global palt = Overloads.palt
global fillp: function(pattern?: number): number
global spr: function(sprite: number, x: number, y: number, w?: number, h?: number, flip_x?: boolean, flip_y?: boolean)
global sspr: function(sx: number, sy: number, sw: number, sh: number, dx: number, dy: number, dw?: number, dh?: number, flip_x?: boolean, flip_y?: boolean)

global add: function<T>(items: {T}, value: T, index?: number): T
global del: function<T>(items: {T}, value: T): T
global deli: function<T>(items: {T}, index?: number): T
global count: function<T>(items: {T}, value?: T): integer
global all: function<T>(items: {T}): function(): T
global foreach: function<T>(items: {T}, visit: function(T))
global inext: function<T>(items: {T}, index?: integer): integer, T
local record Packed
   {any}
   n: integer
end
global pack: function(...: any): Packed
global unpack: function<T>(items: {T}, first?: number, last?: number): T...

local record Phase8Button
   left: integer
   right: integer
   up: integer
   down: integer
   o: integer
   x: integer
end
global button <const>: Phase8Button
local record Phase8Screen
   width: integer
   height: integer
end
global screen <const>: Phase8Screen
local record Phase8Palette
   black: integer
   dark_blue: integer
   dark_purple: integer
   dark_green: integer
   brown: integer
   dark_gray: integer
   light_gray: integer
   white: integer
   red: integer
   orange: integer
   yellow: integer
   green: integer
   blue: integer
   lavender: integer
   pink: integer
   peach: integer
end
global palette <const>: Phase8Palette
global btn = Overloads.button
global btnp = Overloads.button
global sfx: function(effect: number, channel?: number, offset?: number, length?: number): integer
global music: function(pattern: number, fade_ms?: number, channel_mask?: number)

global mget: function(tile_x: number, tile_y: number): integer
global mset: function(tile_x: number, tile_y: number, tile: number)
global map: function(tile_x?: number, tile_y?: number, sx?: number, sy?: number, tile_w?: number, tile_h?: number, layers?: number)
global mapdraw = map
global tline = Overloads.tline

global peek: function(address: number, count?: number): integer...
global peek2 = peek
global peek4: function(address: number, count?: number): number...
global poke: function(address: number, value: number, ...: number)
global poke2 = poke
global poke4 = poke
global memcpy: function(dest: number, src: number, length: number)
global memset: function(dest: number, byte: number, length: number)
global reload: function(dest?: number, src?: number, length?: number, filename?: string): integer
global cstore = reload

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
global band: function(x: number, y: number): number
global bor = band
global bxor = band
global bnot: function(x: number): number
global shl: function(x: number, bits: number): number
global shr = shl
global lshr = shl
global rotl = shl
global rotr = shl

global menuitem = Overloads.menuitem
global tostr: function(value?: any, format_flags?: number | boolean): string
global tonum: function(value: any, format_flags?: number): number
global chr: function(code: number, ...: number): string
global ord: function(text: string, index?: number, count?: number): integer...
global sub: function(text: string, first: number, last?: any): string
global split: function(text: string, separator?: string | number, convert_numbers?: boolean): {string | number}

global cartdata: function(id: string): boolean
global dget: function(index: number): number
global dset: function(index: number, value: number)
global serial: function(channel: number, address: number, length: number): number
global cocreate: function(body: function): thread
global coresume: function(co: thread, ...: any): boolean, any...
global costatus: function(co: thread): string
global yield: function(...: any): any...
