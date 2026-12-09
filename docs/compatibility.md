# Compatibility notes for game authors

Phase8 translates syntax and the library calls listed in the [spec](SPEC.md). It does not implement a desktop Lua VM inside the cartridge.

## Other Lua dialects

[The language examples](../examples/) cover Lua, Teal, Fennel, MoonScript, YueScript, TypeScriptToLua and Luau with darklua. All seven starters run in FAKE-08. That verifies the shown programs, not every language feature or library. TypeScript code must not rely on browser or Node APIs. The Luau example lowers type annotations and compound assignments to standard Lua; it does not convert Luau bytecode or provide Roblox engine services.

## Button names in compiled Lua

Use `btn(button.left)` for `btn(0)`. The six names `left`, `right`, `up`, `down`, `o` and `x` stand for the numbers 0 through 5 in that order. You can use them anywhere you need a number. `button["left"]` also works. The names are case sensitive, even with `--lowercase`. The compiler does not create a `button` table, so you cannot assign to a named button, pass `button` itself to a function, or look up a name computed at runtime.

A local named `button` remains yours. If you declare `global button` or assign directly to the global `button` at the top level, the compiler leaves that namespace alone throughout that file, including in functions defined before the assignment. This choice is per file. If another module supplies your game's global `button`, declare `global button` in each file that uses it. Assigning to `button.left` alone does not declare a namespace.

Phase8 also resolves button names when building native `.pico.lua` and `.p8` entries. For native syntax it uses shrinko8 to distinguish the built-in names from local variables. Numeric and glyph button arguments still work without conversion. Opening an unbuilt source cart directly in PICO-8 does not define `button`.

## Screen dimensions

`screen.width` and `screen.height` both compile to `128`. The last visible pixel is `(127, 127)`. As with `button`, a local `screen` takes precedence, and native entries using the constants need shrinko8 during the build. `screen` is not a table in the running cartridge.

## Numbers

PICO-8 uses signed 16.16 fixed point numbers. The smallest positive step is `1/65536`. On the pinned z8lua runtime, `32767 + 1` wraps to `-32768`, `1 >> 1` is `0.5`, and `-2 >> 1` is `-1`. Use `x // 2` in the source when you want floor division rather than a bit shift. phase8 warns for `32767 + 1`, but not when the same values come from variables. To cap an integer score, check `score < 32767` before incrementing it.

The [fixed point tests](../tests/fixtures/fixedpoint/main.lua) check these results in a packaged cartridge running in FAKE-08. The [operator comparison](../tests/fixtures/operators/main.lua) uses standard Lua as an independent reference only for values and operations where the two number models agree.

## Tables, locals and memory

Each module executes once. Its wrapper keeps its internal locals out of the entry chunk, but each bundled module still costs one outer local. The pinned z8lua VM rejected a generated chunk with 201 module locals even though shrinko8 accepted it at 1,408 tokens. This is a measured emulator limit, not a guarantee of 200 usable locals on PICO-8. Entry locals and compiler helpers use slots too.

Named variadic parameters allocate a `pack(...)` table on every call. Use positional arguments in update loops if you do not need that table. The emulator's process heap is not the cartridge memory budget. The suite does not certify a game's peak memory usage on licensed PICO-8.

## Where compiled code behaves differently from standard Lua

* A named vararg table is a copy. Mutating `args` does not change a later `...` expansion as it can in Lua 5.5.
* `math.min` and `math.max` fold the explicit arguments. If the last argument is a call that returns several values, bind the values you need first.
* `string.byte(s, i, j)` takes an end index in Lua. Phase8 translates it to `ord(s, i, j)`, where the third argument is a count. For example, `string.byte(s, 3, 5)` requests three bytes in Lua but the translated call requests five. Use `string.byte(s, i)` to read one byte at a time.
* `--lowercase` can update literal table indexes that match named fields. It cannot infer keys computed at runtime or supplied in external data. Leave it off for tables with case-sensitive external keys.
* A module that reads `...` receives its module name. Do not rely on a second host loader argument such as an absolute filesystem path.
