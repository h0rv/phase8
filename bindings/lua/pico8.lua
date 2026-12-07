---@meta
-- PICO-8 0.2.7 globals for Lua Language Server. Editor only.
-- Never execute, require, #include, or bundle this file. PICO-8 supplies these functions.
-- In .luarc.json, add "workspace.library": ["./bindings/lua"] if this repo
-- is your workspace root. In a separate cart workspace, use an absolute path.
-- Set "runtime.version": "Lua 5.2" and "runtime.builtin": {"basic":"disable"}
-- in a cart workspace to avoid stock Lua signatures for globals like print and load.
-- These types do not teach LuaLS the PICO-8 parser extensions.
-- The inventory is ../api.txt. The cart defines its own lifecycle callbacks.
-- Reference: https://www.lexaloffle.com/dl/docs/pico-8_manual.txt
-- Changes and aliases: https://www.lexaloffle.com/dl/docs/pico-8_changelog.txt
-- A number is a PICO-8 signed 16.16 fixed point value, not a host Lua float.

-- System and debugging

---Load and run another cart. A breadcrumb lets the player return to this cart.
---@param filename string Local cart name or BBS id starting with '#'.
---@param breadcrumb? string Return menu label.
---@param param_str? string Passed to the next cart through stat(6).
---@return boolean success
---@return string? error_message
function load(filename, breadcrumb, param_str) end

---List carts and directories in the virtual drive. Directory names end in '/'.
---@param directory? string Relative to the current directory.
---@return string[]? entries Unavailable to BBS carts.
function ls(directory) end

---Alias for ls. Returns directory entries locally and nil in BBS carts.
---@param directory? string
---@return string[]? entries
function dir(directory) end

---Restart the current cart from the beginning.
---@param param_str? string Read it in the restarted cart with stat(6).
function run(param_str) end

---Stop the cart and optionally display a message.
---@param message? any
function stop(message) end

---Stop the cart with a diagnostic if the condition is false or nil.
---@param condition any
---@param message? string
function assert(condition, message) end

---Return a stack trace for the calling thread or the supplied coroutine.
---@overload fun(message?: string, level?: integer): string
---@param co thread
---@param message? string
---@param level? integer First stack level to report.
---@return string traceback
function trace(co, message, level) end

---Restore the default draw and hardware state in RAM at 0x5f00 through 0x5f7f.
function reset() end

---Show the back buffer and wait for the next frame in a custom main loop.
function flip() end

---Write to the host console, a file, or the clipboard ('@clip').
---@param value? any
---@param filename? string Omit to write to the console.
---@param overwrite? boolean Replace the file instead of appending.
---@param save_to_desktop? boolean Use the desktop instead of the current directory.
function printh(value, filename, overwrite, save_to_desktop) end

---Return elapsed cart time in seconds. It stays constant during an update.
---@return number seconds
function time() end

---Alias for time.
---@return number seconds
function t() end

---Read system state. The result depends on the query (e.g. 1: CPU, 6: cart parameter,
---30: key ready, 31: character, 32 and 33: mouse position, 57: music playing).
---@overload fun(id: 0|1|7|32|33|34|36|38|39): number
---@overload fun(id: 4|6|31|124): string
---@overload fun(id: 30|57|110|120|121): boolean
---@overload fun(id: 100): string?
---@param id integer
---@return number|string|boolean|nil value
function stat(id) end

---Request a host action, such as 'pause', 'reset', 'screen', or 'set_title'.
---@param command string
---@param p1? number|string Depends on the command, e.g. a scale or window title.
---@param p2? number For 'screen' and 'video', positive saves in the current folder.
function extcmd(command, p1, p2) end

---Set a pause menu item, or remove it by passing only its index.
---@param index integer|nil Slot 1 to 5. Use nil inside a callback to update its item.
---@param label? string Up to 16 characters.
---@param callback? fun(buttons: integer): boolean? Receives left/right/X bits. Return true to keep the menu open.
function menuitem(index, label, callback) end

-- Graphics, sprites and maps

---Clip drawing to a rectangle. With no arguments, restore the full screen.
---@overload fun(): number, number, number, number
---@param x number
---@param y number
---@param width number
---@param height number
---@param intersect? boolean Intersect with the previous clip rectangle.
---@return number prev_x, number prev_y, number prev_width, number prev_height
function clip(x, y, width, height, intersect) end

---Set the screen pixel at (x,y). Omit col to use the current draw colour.
---@param x number
---@param y number
---@param col? number
function pset(x, y, col) end

---Read the colour of a screen pixel. Outside the screen the default result is 0.
---@param x number
---@param y number
---@return integer colour
function pget(x, y) end

---Read the colour of a sprite sheet pixel, not a screen pixel.
---@param x number
---@param y number
---@return integer colour
function sget(x, y) end

---Set the colour of a sprite sheet pixel.
---@param x number
---@param y number
---@param col? number Defaults to the draw colour.
function sset(x, y, col) end

---Read a single sprite flag, or all eight flags as a bitfield.
---@overload fun(sprite: integer): integer
---@param sprite integer
---@param flag integer Bit index 0 to 7.
---@return boolean enabled
function fget(sprite, flag) end

---Set one sprite flag, or replace all eight flags by passing a bitfield.
---@overload fun(sprite: integer, flags: integer)
---@param sprite integer
---@param flag integer Bit index 0 to 7.
---@param enabled boolean
function fset(sprite, flag, enabled) end

---Print at (x,y) or at the cursor. Cursor form appends a newline by default.
---The results are the maximum cursor coordinates reached during printing.
---@overload fun(value?: any, col?: number): number, number
---@param value any
---@param x number
---@param y number
---@param col? number
---@return number max_x, number max_y
function print(value, x, y, col) end

---Move the text cursor and optionally change the draw colour.
---@param x number
---@param y number
---@param col? number
---@return number prev_x, number prev_y, number prev_col
function cursor(x, y, col) end

---Select the draw colour. With no argument the new colour is 6.
---@param col? number
---@return number previous
function color(col) end

---Clear the screen (default black), reset the clip rectangle and home the cursor.
---@param col? number
function cls(col) end

---Subtract (x,y) from drawing coordinates. Omit both arguments to reset.
---@overload fun(): number, number
---@param x number
---@param y number
---@return number prev_x, number prev_y
function camera(x, y) end

---Draw a circle outline. A negative radius draws nothing.
---@param x number
---@param y number
---@param radius number
---@param col? number
function circ(x, y, radius, col) end

---Fill a circle centred at (x,y).
---@param x number
---@param y number
---@param radius number
---@param col? number
function circfill(x, y, radius, col) end

---Outline an ellipse inside the given opposite corners.
---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param col? number
function oval(x0, y0, x1, y1, col) end

---Fill an ellipse inside the given opposite corners.
---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param col? number
function ovalfill(x0, y0, x1, y1, col) end

---Draw a segment. The short form continues from the previous endpoint.
---Call line() before a path so its first short call only sets the starting point.
---@overload fun()
---@overload fun(x: number, y: number, col?: number)
---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param col? number
function line(x0, y0, x1, y1, col) end

---Outline a rectangle, including the pixels at both corners.
---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param col? number
function rect(x0, y0, x1, y1, col) end

---Fill a rectangle, including the pixels at both corners.
---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param col? number
function rectfill(x0, y0, x1, y1, col) end

---Outline a rounded rectangle. Width and height are in pixels, not end coordinates.
---@param x number
---@param y number
---@param width number
---@param height number
---@param radius? number Defaults to 0; at most half the shorter side.
---@param col? number
function rrect(x, y, width, height, radius, col) end

---Fill a rounded rectangle. Width and height must be positive.
---@param x number
---@param y number
---@param width number
---@param height number
---@param radius? number Defaults to 0; at most half the shorter side.
---@param col? number
function rrectfill(x, y, width, height, radius, col) end

---Remap one colour or a table of colours. With no arguments, reset all palettes
---and transparency. With a palette index alone, reset only that palette.
---@overload fun()
---@overload fun(palette: integer)
---@overload fun(colours: table<integer, integer>, palette?: integer)
---@param source integer
---@param target integer
---@param palette? integer 0: draw, 1: display, 2: secondary.
---@return integer previous Previous mapping for the single colour.
function pal(source, target, palette) end

---Set sprite colour transparency. With no arguments reset to colour 0 only.
---With a bitfield, bit 15 controls colour 0 and bit 0 controls colour 15.
---@overload fun(): integer
---@overload fun(mask: integer): integer
---@param colour integer
---@param transparent boolean
---@return boolean previous
function palt(colour, transparent) end

---Select the 4 by 4 fill pattern. Fractional bits control transparency and sprite use.
---@param pattern? number Defaults to a solid fill.
---@return number previous
function fillp(pattern) end

---Draw sprites starting at index n, at screen pixel (x,y).
---@param n integer Sprite index 0 to 255.
---@param x number
---@param y number
---@param width? number Width in sprites, default 1.
---@param height? number Height in sprites, default 1.
---@param flip_x? boolean
---@param flip_y? boolean
function spr(n, x, y, width, height, flip_x, flip_y) end

---Copy a sprite sheet rectangle to the screen, optionally stretching or flipping it.
---@param sx number Source x in pixels.
---@param sy number Source y in pixels.
---@param sw number Source width in pixels.
---@param sh number Source height in pixels.
---@param dx number Destination x in pixels.
---@param dy number Destination y in pixels.
---@param dw? number Defaults to sw.
---@param dh? number Defaults to sh.
---@param flip_x? boolean
---@param flip_y? boolean
function sspr(sx, sy, sw, sh, dx, dy, dw, dh, flip_x, flip_y) end

---Read a map cell. The default value outside the map is 0.
---@param x number Column in tiles.
---@param y number Row in tiles.
---@return integer tile
function mget(x, y) end

---Write a sprite index or other byte to a map cell.
---@param x number Column in tiles.
---@param y number Row in tiles.
---@param tile integer
function mset(x, y, tile) end

---Draw map tiles at a screen position. With no arguments, draw the whole map.
---@param tile_x? number First map column.
---@param tile_y? number First map row.
---@param sx? number Screen x in pixels.
---@param sy? number Screen y in pixels.
---@param tile_w? number Width in tiles.
---@param tile_h? number Height in tiles.
---@param layers? integer Sprite flag mask.
function map(tile_x, tile_y, sx, sy, tile_w, tile_h, layers) end

---Legacy name for map. Source coordinates and size are in tiles; destination is in pixels.
---@param tile_x? number
---@param tile_y? number
---@param sx? number
---@param sy? number
---@param tile_w? number
---@param tile_h? number
---@param layers? integer Sprite flag mask.
function mapdraw(tile_x, tile_y, sx, sy, tile_w, tile_h, layers) end

---Draw a line textured from map tiles. With one argument, set coordinate precision.
---@overload fun(fraction_bits: integer)
---@param x0 number
---@param y0 number
---@param x1 number
---@param y1 number
---@param mx number Starting map x, in tiles by default.
---@param my number Starting map y, in tiles by default.
---@param mdx? number Map x step per screen pixel, default 1/8.
---@param mdy? number Map y step per screen pixel, default 0.
---@param layers? integer Sprite flag mask.
function tline(x0, y0, x1, y1, mx, my, mdx, mdy, layers) end

-- Input and sound

---Test a held button. With no arguments return the button bits for players 0 and 1.
---@overload fun(): integer
---@param button integer 0 to 5: left, right, up, down, O, X.
---@param player? integer Controller 0 to 7, default 0.
---@return boolean held
function btn(button, player) end

---Test a new button press, including automatic repeats. No arguments returns a bitfield.
---@overload fun(): integer
---@param button integer 0 to 5: left, right, up, down, O, X.
---@param player? integer Controller 0 to 7, default 0.
---@return boolean pressed
function btnp(button, player) end

---Play a sound effect. Use -1 to stop a channel and -2 to release its loop.
---@param n integer Sound index 0 to 63, or a command.
---@param channel? integer 0 to 3, -1 for automatic choice, -2 to stop this sound everywhere.
---@param offset? number Starting note, default 0.
---@param length? number Number of notes to play.
---@return integer? played_on Channel chosen when the sound starts.
function sfx(n, channel, offset, length) end

---Start a music pattern, or stop music with pattern -1.
---@param pattern integer Pattern 0 to 63, or -1.
---@param fade_ms? number Fade duration in milliseconds.
---@param channel_mask? integer Channels to reserve for music.
function music(pattern, fade_ms, channel_mask) end

-- RAM, persistent storage and GPIO

---Read one byte, or return count consecutive bytes as separate results.
---@param address integer
---@param count? integer Maximum 8192.
---@return integer ...
function peek(address, count) end

---Read one or more little-endian 16-bit integers from consecutive byte addresses, stepping by two.
---@param address integer Need not be aligned.
---@param count? integer
---@return integer ...
function peek2(address, count) end

---Read one or more little-endian 32-bit words as PICO-8 fixed point numbers.
---@param address integer Need not be aligned.
---@param count? integer
---@return number ...
function peek4(address, count) end

---Write consecutive bytes starting at address.
---@param address integer
---@param value integer
---@param ... integer More byte values.
function poke(address, value, ...) end

---Write consecutive little-endian 16-bit integers starting at address.
---@param address integer
---@param value integer
---@param ... integer
function poke2(address, value, ...) end

---Write consecutive fixed point numbers as raw little-endian 32-bit words.
---@param address integer
---@param value number
---@param ... number
function poke4(address, value, ...) end

---Copy bytes within RAM. The source and destination may overlap.
---@param dest integer
---@param source integer
---@param length integer Byte count.
function memcpy(dest, source, length) end

---Fill a range of RAM with one byte value.
---@param dest integer
---@param value integer Byte to repeat.
---@param length integer Byte count.
function memset(dest, value, length) end

---Copy cart data into base RAM. Omit all arguments to reload the current cart data.
---@overload fun(): integer
---@param dest integer RAM address.
---@param source integer Cart address below 0x4300.
---@param length integer Byte count.
---@param filename? string Local source cart.
---@return integer bytes_read
function reload(dest, source, length, filename) end

---Copy base RAM into cart storage below the code section. With no arguments copy 0x4300 bytes.
---@overload fun(): integer
---@param dest integer Cart address.
---@param source integer RAM address.
---@param length integer Byte count.
---@param filename? string Local destination cart.
---@return integer bytes_written
function cstore(dest, source, length, filename) end

---Open a persistent store of 64 numbers. Version 0.2.7 allows up to four distinct ids per session.
---@param id string Up to 64 lowercase letters, digits, or underscores.
---@return boolean loaded True if previous data was found.
function cartdata(id) end

---Read one number from the store opened with cartdata.
---@param index integer Slot 0 to 63.
---@return number value
function dget(index) end

---Write one number to the store opened with cartdata. Writes are saved automatically.
---@param index integer Slot 0 to 63.
---@param value number
function dset(index, value) end

---Transfer data between RAM and a serial channel. Host platform and cart origin limit availability.
---@overload fun(channel: 255, delay_us: number): number
---@param channel integer GPIO pin, LED string or host stream.
---@param address integer RAM address of the transfer buffer.
---@param length number Byte count; fractions of 1/8 allow partial bytes.
---@return number transferred Number of bytes processed.
function serial(channel, address, length) end

-- Tables and variable argument lists

---Append a value or insert it at a one-based index, shifting later items up.
---@generic T
---@param list T[]
---@param value T
---@param index? integer
---@return T inserted
function add(list, value, index) end

---Remove the first matching value and close the gap. No match returns no value.
---@generic T
---@param list T[]
---@param value T
---@return T? removed
function del(list, value) end

---Remove the item at index, or the last item when no index is given.
---@generic T
---@param list T[]
---@param index? integer
---@return T? removed
function deli(list, index) end

---Count array entries, or count occurrences of a particular value.
---@generic T
---@param list T[]
---@param value? T
---@return integer count
function count(list, value) end

---Iterate over the values of a one-based array in order.
---@generic T
---@param list T[]
---@return fun(): T iterator
function all(list) end

---Call visit once for each array value, in order.
---@generic T
---@param list T[]
---@param visit fun(value: T)
function foreach(list, visit) end

---Return the next key and value in unspecified order. A nil key starts traversal.
---@generic K, V
---@param tbl table<K, V>
---@param key? K
---@return K? next_key, V? value
function next(tbl, key) end

---Advance to the next array index and value. Traversal ends at the first absent entry.
---@generic T
---@param list T[]
---@param index? integer Previous index, initially 0.
---@return integer? next_index, T? value
function inext(list, index) end

---Iterate over all key/value pairs. Unlike all, this includes non-array keys.
---@generic K, V
---@param tbl table<K, V>
---@return fun(state: table<K,V>, key?: K): K, V iterator
---@return table<K,V> state
---@return nil initial_key
function pairs(tbl) end

---Iterate over consecutive index/value pairs starting at index 1.
---@generic T
---@param list T[]
---@return fun(state: T[], index: integer): integer, T iterator
---@return T[] state
---@return integer initial_index
function ipairs(list) end

---Collect the arguments in a table. Field n counts all arguments, including nils.
---@param ... any
---@return { [integer]: any, n: integer } packed
function pack(...) end

---Return a slice of array entries as separate results. Indices default to 1 and #list.
---@generic T
---@param list T[]
---@param first? integer
---@param last? integer Inclusive.
---@return T ...
function unpack(list, first, last) end

---Return arguments starting at index. A negative index counts back from the end.
---Pass '#' to get the argument count instead, including nils.
---@overload fun(index: '#', ...: any): integer
---@param index integer
---@param ... any
---@return any ...
function select(index, ...) end

---Set or clear a table's metatable and return the original table.
---@generic T: table
---@param tbl T
---@param metatable table|nil
---@return T
function setmetatable(tbl, metatable) end

---Get the metatable, its __metatable protection value, or nil if there is no metatable.
---@param value any
---@return any metatable
function getmetatable(value) end

---Write a table entry without calling __newindex.
---@generic T: table
---@param tbl T
---@param key any
---@param value any
---@return T tbl
function rawset(tbl, key, value) end

---Read a table entry without calling __index.
---@generic K, V
---@param tbl table<K,V>
---@param key K
---@return V? value
function rawget(tbl, key) end

---Compare values without calling __eq.
---@param a any
---@param b any
---@return boolean equal
function rawequal(a, b) end

---Get the length of a string or array without calling __len.
---@param value string|table
---@return integer length
function rawlen(value) end

-- Numbers and bit operations

---Return the larger of two numbers. Missing arguments count as zero.
---@param x? number
---@param y? number
---@return number
function max(x, y) end

---Return the smaller of two numbers. Missing arguments count as zero.
---@param x? number
---@param y? number
---@return number
function min(x, y) end

---Return the middle of three values. Missing arguments count as zero.
---mid(low, value, high) clamps a value to a range.
---@param x? number
---@param y? number
---@param z? number
---@return number
function mid(x, y, z) end

---Round down to the nearest integer.
---@param x number
---@return integer
function flr(x) end

---Round up to the nearest integer.
---@param x number
---@return integer
function ceil(x) end

---Return the absolute value of x.
---@param x number
---@return number
function abs(x) end

---Return -1 for negative numbers and 1 otherwise, including zero.
---@param x number
---@return integer
function sgn(x) end

---Return the square root of x, or zero if x is negative.
---@param x number
---@return number
function sqrt(x) end

---Return the cosine of an angle measured in turns, not radians.
---@param turns number
---@return number
function cos(turns) end

---Return screen-space sine: sin(0.25) is -1 because screen y increases downwards.
---@param turns number
---@return number
function sin(turns) end

---Return the direction of a screen-space vector in turns, from 0 up to 1.
---@param dx number Horizontal component first.
---@param dy number Vertical component second.
---@return number turns
function atan2(dx, dy) end

---Choose an array entry, or generate a number from zero up to but excluding a limit (default 1).
---@generic T
---@overload fun(limit?: number): number
---@param list T[]
---@return T? value Nil for an empty list.
function rnd(list) end

---Seed the random number generator to repeat a sequence of rnd results.
---@param seed number
function srand(seed) end

---Return the bitwise AND of two fixed point words.
---@param x number
---@param y number
---@return number
function band(x, y) end

---Return the bitwise OR of two fixed point words.
---@param x number
---@param y number
---@return number
function bor(x, y) end

---Return the bitwise exclusive OR of two fixed point words.
---@param x number
---@param y number
---@return number
function bxor(x, y) end

---Invert all 32 bits of a fixed point word.
---@param x number
---@return number
function bnot(x) end

---Shift left, bringing in zero bits.
---@param x number
---@param bits integer
---@return number
function shl(x, bits) end

---Shift right, preserving the sign bit.
---@param x number
---@param bits integer
---@return number
function shr(x, bits) end

---Shift right, bringing in zero bits regardless of sign.
---@param x number
---@param bits integer
---@return number
function lshr(x, bits) end

---Rotate all 32 bits left. Bits leaving the high end enter the low end.
---@param x number
---@param bits integer
---@return number
function rotl(x, bits) end

---Rotate all 32 bits right. Bits leaving the low end enter the high end.
---@param x number
---@param bits integer
---@return number
function rotr(x, bits) end

-- Strings and conversions

---Convert a value to display text. No argument gives an empty string; nil gives '[nil]'.
---@param value? any
---@param flags? integer|boolean Bit 0: hexadecimal; bit 1: signed raw integer. True selects hexadecimal.
---@return string
function tostr(value, flags) end

---Convert to a fixed point number. Failure returns no value unless flag 4 requests zero.
---@param value any
---@param flags? integer Bit 0: hexadecimal input; bit 1: raw signed integer; bit 2: zero on failure.
---@return number?
function tonum(value, flags) end

---Build a P8SCII string from character codes in the range 0 to 255.
---@param first integer
---@param ... integer
---@return string
function chr(first, ...) end

---Read one or more P8SCII character codes. An invalid starting index gives nil.
---@param text string
---@param index? integer One-based, default 1.
---@param count? integer Maximum number of results.
---@return integer? first
---@return integer ...
function ord(text, index, count) end

---Return the substring from first through last, inclusive. A nonnumeric last selects one character.
---@param text string
---@param first integer One-based; negative indices count from the end.
---@param last? any Defaults to the end of the string.
---@return string
function sub(text, first, last) end

---Split on a delimiter (default comma) or into groups of a given length.
---Empty fields are empty strings. Numeric fields become numbers unless disabled.
---@overload fun(text: string, separator: string|integer|nil, convert_numbers: false): string[]
---@param text string
---@param separator? string|integer
---@param convert_numbers? boolean Defaults to true.
---@return (number|string)[] fields
function split(text, separator, convert_numbers) end

---Return the runtime type name, such as 'number', 'string', 'thread', or 'nil'.
---@param value any
---@return string name
function type(value) end

-- Coroutines

---Create a suspended coroutine. The first coresume call passes arguments to f.
---@param f function
---@return thread co
function cocreate(f) end

---Resume a coroutine until it yields, returns, or fails. Failure returns false and an error.
---@param co thread
---@param ... any Arguments to the function or results passed back to yield.
---@return boolean success
---@return any ... Yielded values, return values, or the error message.
function coresume(co, ...) end

---Report the execution state of a coroutine.
---@param co thread
---@return 'running'|'normal'|'suspended'|'dead' state
function costatus(co) end

---Suspend this coroutine, passing values to coresume. The next resume supplies the results.
---@param ... any
---@return any ...
function yield(...) end
