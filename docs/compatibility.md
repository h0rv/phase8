# Compatibility notes for game authors

Phase8 translates syntax and the library calls listed in the [spec](SPEC.md). It does not implement a desktop Lua VM inside the cartridge.

## Other Lua dialects

[The language examples](../examples/) cover Lua, Teal, Fennel, MoonScript, YueScript, TypeScriptToLua and Luau with darklua. All seven starters run in FAKE-08. That verifies the shown programs, not every language feature or library. TypeScript code must not rely on browser or Node APIs. The Luau example lowers type annotations and compound assignments to standard Lua; it does not convert Luau bytecode or provide Roblox engine services.

## Numbers

PICO-8 uses signed 16.16 fixed point numbers. The smallest positive step is `1/65536`. On the pinned z8lua runtime, `32767 + 1` wraps to `-32768`, `1 >> 1` is `0.5`, and `-2 >> 1` is `-1`. Use `x // 2` in the source when you want floor division rather than a bit shift. Warnings about out-of-range literals do not detect overflow in later computations.

Run `mise run fake08` to check the [fixed point probes](../tests/fixtures/fixedpoint/main.lua) in a packaged cart. The [operator comparison](../tests/fixtures/operators/main.lua) uses standard Lua as an independent reference only for values and operations where the two number models agree.

## Tables, locals and memory

Each module executes once. Its wrapper keeps its internal locals out of the entry chunk, but each bundled module still costs one outer local. The pinned z8lua VM rejected a generated chunk with 201 module locals even though shrinko8 accepted it at 1,408 tokens. This is a measured emulator limit, not a guarantee of 200 usable locals on PICO-8. Entry locals and compiler helpers use slots too.

Named variadic parameters allocate a `pack(...)` table on every call. Use positional arguments in update loops if you do not need that table. The emulator's process heap is not the cartridge memory budget. The suite does not certify a game's peak memory usage on licensed PICO-8.

## Limits of the v1 rewrite rules

* A named vararg table is a copy. Mutating `args` does not change a later `...` expansion as it can in Lua 5.5.
* `math.min` and `math.max` fold the explicit arguments. If the last argument is a call that returns several values, bind the values you need first.
* `string.byte(s, i, j)` takes an end index in Lua. The specified native `ord(s, i, j)` mapping treats the third argument as a count. Use the one-byte form when you need portable behavior.
* `--lowercase` can update literal table indexes that match named fields. It cannot infer keys computed at runtime or supplied in external data. Leave it off for tables with case-sensitive external keys.
* A module that reads `...` receives its module name. Do not rely on a second host loader argument such as an absolute filesystem path.
