---@meta

---@class (exact) Phase8Button
---@field left 0
---@field right 1
---@field up 2
---@field down 3
---@field o 4
---@field x 5
---@type Phase8Button
button = nil

---@class (exact) Phase8Screen
---@field width 128
---@field height 128
---@type Phase8Screen
screen = nil

---@class (exact) Phase8Palette
---@field black 0
---@field dark_blue 1
---@field dark_purple 2
---@field dark_green 3
---@field brown 4
---@field dark_gray 5
---@field light_gray 6
---@field white 7
---@field red 8
---@field orange 9
---@field yellow 10
---@field green 11
---@field blue 12
---@field lavender 13
---@field pink 14
---@field peach 15
---@type Phase8Palette
palette = nil

---@param filename string
---@param breadcrumb? string
---@param param_str? string
---@return boolean success
---@return string? error_message
function load(filename, breadcrumb, param_str) end

---@param directory? string
---@return string[]? entries
function ls(directory) end

---@param directory? string
---@return string[]? entries
function dir(directory) end

---@param param_str? string
function run(param_str) end

---@param message? any
function stop(message) end

---@param condition any
---@param message? string
function assert(condition, message) end

---@overload fun(message?: string, level?: integer): string
---@param co thread
---@param message? string
---@param level? integer
---@return string traceback
function trace(co, message, level) end

function reset() end

function flip() end

---@param value? any
---@param filename? string
---@param overwrite? boolean
---@param save_to_desktop? boolean
function printh(value, filename, overwrite, save_to_desktop) end

---@return number seconds
function time() end

---@return number seconds
function t() end

---@overload fun(id: 0|1|7|32|33|34|36|38|39): number
---@overload fun(id: 4|6|31|124): string
---@overload fun(id: 30|57|110|120|121): boolean
---@overload fun(id: 100): string?
---@param id integer
---@return number|string|boolean|nil value
function stat(id) end

---@param command string
---@param p1? number|string
---@param p2? number
function extcmd(command, p1, p2) end

---@param index integer|nil
---@param label? string
---@param callback? fun(buttons: integer): boolean?
function menuitem(index, label, callback) end

---@overload fun(): number, number, number, number
---@param x number
---@param y number
---@param width number
---@param height number
---@param intersect? boolean
---@return number prev_x, number prev_y, number prev_width, number prev_height
function clip(x, y, width, height, intersect) end

---@param x number
---@param y number
---@param col? number
function pset(x, y, col) end

---@param x number
---@param y number
---@return integer colour
function pget(x, y) end

---@param x number
---@param y number
---@return integer colour
function sget(x, y) end

---@param x number
---@param y number
---@param col? number
function sset(x, y, col) end

---@overload fun(sprite: integer): integer
---@param sprite integer
---@param flag integer
---@return boolean enabled
function fget(sprite, flag) end

---@overload fun(sprite: integer, flags: integer)
---@param sprite integer
---@param flag integer
---@param enabled boolean
function fset(sprite, flag, enabled) end

---@overload fun(value?: any, col?: number): number, number
---@param value any
---@param x number
---@param y number
---@param col? number
---@return number max_x, number max_y
function print(value, x, y, col) end

---@param x number
---@param y number
---@param col? number
---@return number prev_x, number prev_y, number prev_col
function cursor(x, y, col) end

---@param col? number
---@return number previous
function color(col) end

---@param col? number
function cls(col) end

---@overload fun(): number, number
---@param x number
---@param y number
---@return number prev_x, number prev_y
function camera(x, y) end

---@param x number
---@param y number
---@param radius number
---@param col? number
function circ(x, y, radius, col) end

---@param x number
---@param y number
---@param radius number
---@param col? number
function circfill(x, y, radius, col) end

---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param col? number
function oval(x0, y0, x1, y1, col) end

---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param col? number
function ovalfill(x0, y0, x1, y1, col) end

---@overload fun()
---@overload fun(x: number, y: number, col?: number)
---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param col? number
function line(x0, y0, x1, y1, col) end

---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param col? number
function rect(x0, y0, x1, y1, col) end

---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param col? number
function rectfill(x0, y0, x1, y1, col) end

---@param x number
---@param y number
---@param width number
---@param height number
---@param radius? number
---@param col? number
function rrect(x, y, width, height, radius, col) end

---@param x number
---@param y number
---@param width number
---@param height number
---@param radius? number
---@param col? number
function rrectfill(x, y, width, height, radius, col) end

---@overload fun()
---@overload fun(palette: integer)
---@overload fun(colours: table<integer, integer>, palette?: integer)
---@param source integer
---@param target integer
---@param palette? integer
---@return integer previous
function pal(source, target, palette) end

---@overload fun(): integer
---@overload fun(mask: integer): integer
---@param colour integer
---@param transparent boolean
---@return boolean previous
function palt(colour, transparent) end

---@param pattern? number
---@return number previous
function fillp(pattern) end

---@param n integer
---@param x number
---@param y number
---@param width? number
---@param height? number
---@param flip_x? boolean
---@param flip_y? boolean
function spr(n, x, y, width, height, flip_x, flip_y) end

---@param sx number
---@param sy number
---@param sw number
---@param sh number
---@param dx number
---@param dy number
---@param dw? number
---@param dh? number
---@param flip_x? boolean
---@param flip_y? boolean
function sspr(sx, sy, sw, sh, dx, dy, dw, dh, flip_x, flip_y) end

---@param x number
---@param y number
---@return integer tile
function mget(x, y) end

---@param x number
---@param y number
---@param tile integer
function mset(x, y, tile) end

---@param tile_x? number
---@param tile_y? number
---@param sx? number
---@param sy? number
---@param tile_w? number
---@param tile_h? number
---@param layers? integer
function map(tile_x, tile_y, sx, sy, tile_w, tile_h, layers) end

---@param tile_x? number
---@param tile_y? number
---@param sx? number
---@param sy? number
---@param tile_w? number
---@param tile_h? number
---@param layers? integer
function mapdraw(tile_x, tile_y, sx, sy, tile_w, tile_h, layers) end

---@overload fun(fraction_bits: integer)
---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param mx number
---@param my number
---@param mdx? number
---@param mdy? number
---@param layers? integer
function tline(x0, y0, x1, y1, mx, my, mdx, mdy, layers) end

---@overload fun(): integer
---@param button integer
---@param player? integer
---@return boolean held
function btn(button, player) end

---@overload fun(): integer
---@param button integer
---@param player? integer
---@return boolean pressed
function btnp(button, player) end

---@param n integer
---@param channel? integer
---@param offset? number
---@param length? number
---@return integer? played_on
function sfx(n, channel, offset, length) end

---@param pattern integer
---@param fade_ms? number
---@param channel_mask? integer
function music(pattern, fade_ms, channel_mask) end

---@param address integer
---@param count? integer
---@return integer ...
function peek(address, count) end

---@param address integer
---@param count? integer
---@return integer ...
function peek2(address, count) end

---@param address integer
---@param count? integer
---@return number ...
function peek4(address, count) end

---@param address integer
---@param value integer
---@param ... integer
function poke(address, value, ...) end

---@param address integer
---@param value integer
---@param ... integer
function poke2(address, value, ...) end

---@param address integer
---@param value number
---@param ... number
function poke4(address, value, ...) end

---@param dest integer
---@param source integer
---@param length integer
function memcpy(dest, source, length) end

---@param dest integer
---@param value integer
---@param length integer
function memset(dest, value, length) end

---@overload fun(): integer
---@param dest integer
---@param source integer
---@param length integer
---@param filename? string
---@return integer bytes_read
function reload(dest, source, length, filename) end

---@overload fun(): integer
---@param dest integer
---@param source integer
---@param length integer
---@param filename? string
---@return integer bytes_written
function cstore(dest, source, length, filename) end

---@param id string
---@return boolean loaded
function cartdata(id) end

---@param index integer
---@return number value
function dget(index) end

---@param index integer
---@param value number
function dset(index, value) end

---@overload fun(channel: 255, delay_us: number): number
---@param channel integer
---@param address integer
---@param length number
---@return number transferred
function serial(channel, address, length) end

---@generic T
---@param list T[]
---@param value T
---@param index? integer
---@return T inserted
function add(list, value, index) end

---@generic T
---@param list T[]
---@param value T
---@return T? removed
function del(list, value) end

---@generic T
---@param list T[]
---@param index? integer
---@return T? removed
function deli(list, index) end

---@generic T
---@param list T[]
---@param value? T
---@return integer count
function count(list, value) end

---@generic T
---@param list T[]
---@return fun(): T iterator
function all(list) end

---@generic T
---@param list T[]
---@param visit fun(value: T)
function foreach(list, visit) end

---@generic K, V
---@param tbl table<K, V>
---@param key? K
---@return K? next_key, V? value
function next(tbl, key) end

---@generic T
---@param list T[]
---@param index? integer
---@return integer? next_index, T? value
function inext(list, index) end

---@generic K, V
---@param tbl table<K, V>
---@return fun(state: table<K,V>, key?: K): K, V iterator
---@return table<K,V> state
---@return nil initial_key
function pairs(tbl) end

---@generic T
---@param list T[]
---@return fun(state: T[], index: integer): integer, T iterator
---@return T[] state
---@return integer initial_index
function ipairs(list) end

---@param ... any
---@return { [integer]: any, n: integer } packed
function pack(...) end

---@generic T
---@param list T[]
---@param first? integer
---@param last? integer
---@return T ...
function unpack(list, first, last) end

---@overload fun(index: '#', ...: any): integer
---@param index integer
---@param ... any
---@return any ...
function select(index, ...) end

---@generic T: table
---@param tbl T
---@param metatable table|nil
---@return T
function setmetatable(tbl, metatable) end

---@param value any
---@return any metatable
function getmetatable(value) end

---@generic T: table
---@param tbl T
---@param key any
---@param value any
---@return T tbl
function rawset(tbl, key, value) end

---@generic K, V
---@param tbl table<K,V>
---@param key K
---@return V? value
function rawget(tbl, key) end

---@param a any
---@param b any
---@return boolean equal
function rawequal(a, b) end

---@param value string|table
---@return integer length
function rawlen(value) end

---@param x? number
---@param y? number
---@return number
function max(x, y) end

---@param x? number
---@param y? number
---@return number
function min(x, y) end

---@param x? number
---@param y? number
---@param z? number
---@return number
function mid(x, y, z) end

---@param x number
---@return integer
function flr(x) end

---@param x number
---@return integer
function ceil(x) end

---@param x number
---@return number
function abs(x) end

---@param x number
---@return integer
function sgn(x) end

---@param x number
---@return number
function sqrt(x) end

---@param turns number
---@return number
function cos(turns) end

---@param turns number
---@return number
function sin(turns) end

---@param dx number
---@param dy number
---@return number turns
function atan2(dx, dy) end

---@generic T
---@overload fun(limit?: number): number
---@param list T[]
---@return T? value
function rnd(list) end

---@param seed number
function srand(seed) end

---@param x number
---@param y number
---@return number
function band(x, y) end

---@param x number
---@param y number
---@return number
function bor(x, y) end

---@param x number
---@param y number
---@return number
function bxor(x, y) end

---@param x number
---@return number
function bnot(x) end

---@param x number
---@param bits integer
---@return number
function shl(x, bits) end

---@param x number
---@param bits integer
---@return number
function shr(x, bits) end

---@param x number
---@param bits integer
---@return number
function lshr(x, bits) end

---@param x number
---@param bits integer
---@return number
function rotl(x, bits) end

---@param x number
---@param bits integer
---@return number
function rotr(x, bits) end

---@param value? any
---@param flags? integer|boolean
---@return string
function tostr(value, flags) end

---@param value any
---@param flags? integer
---@return number?
function tonum(value, flags) end

---@param first integer
---@param ... integer
---@return string
function chr(first, ...) end

---@param text string
---@param index? integer
---@param count? integer
---@return integer? first
---@return integer ...
function ord(text, index, count) end

---@param text string
---@param first integer
---@param last? any
---@return string
function sub(text, first, last) end

---@overload fun(text: string, separator: string|integer|nil, convert_numbers: false): string[]
---@param text string
---@param separator? string|integer
---@param convert_numbers? boolean
---@return (number|string)[] fields
function split(text, separator, convert_numbers) end

---@param value any
---@return string name
function type(value) end

---@param f function
---@return thread co
function cocreate(f) end

---@param co thread
---@param ... any
---@return boolean success
---@return any ...
function coresume(co, ...) end

---@param co thread
---@return 'running'|'normal'|'suspended'|'dead' state
function costatus(co) end

---@param ... any
---@return any ...
function yield(...) end
