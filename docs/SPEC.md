# Phase8 compiler reference

Phase8 compiles standard Lua source to PICO-8 Lua (also called P8 Lua). The compiler is written in Fennel. The [standalone build](../dist/phase8.lua) runs on Lua 5.4 or 5.5 without Fennel or native extensions. The compiler produces unminified source; it does not package sprites, sounds or other cartridge data.

## Commands

```sh
phase8 main.lua -o game.pico.lua
phase8 run main.lua
```

The first command writes the compiled source to `game.pico.lua`. The second builds a temporary cartridge and opens it in a player. See [Run a game](https://horv.co/phase8/package.html#tools) for player setup and supported entry files.

| Compiler option | Effect |
| --- | --- |
| `--path DIR` | Search an additional directory for modules. Repeat for more than one directory. |
| `--shims` | Include a Lua implementation of `table.concat` if the program uses it. |
| `--lowercase` | Lowercase identifiers and add suffixes where needed to avoid name collisions. |
| `--no-bundle` | Compile the entry file without resolving its imports. |

Compilation succeeds with exit status 0. A compile error has status 1. Warnings and errors go to standard error with the filename, line and column.

## Import PICO-8 code

```sh
phase8 game.p8 -o main.lua
phase8 game.pico.lua -o main.lua
phase8 --to-lua raw.lua -o main.lua
```

The input filename selects the source dialect. The first form reads the `__lua__` section of a text cartridge. The other forms take raw PICO-8 Lua. Conversion targets standard Lua syntax, keeps console API names and does not execute the input. Use an expanded text source rather than a PNG cartridge or `#include` directive. Lua’s arithmetic still uses Lua numbers, not the console’s fixed-point format.

## Project builds

`phase8 build` searches the current directory and its parents for the nearest `phase8.config.lua` and saves a text cartridge. Relative project paths start in the directory containing that file. `phase8 run` does the same build, then opens the saved cartridge. `phase8 run FILE` uses a temporary cartridge instead and does not read the project file.

The entry extension selects the language compiler. For a TypeScript project, phase8 searches from the entry directory up to the project root for `tsconfig.json`. It searches upward for `node_modules/.bin/tstl` unless `tools.tstl` is set. The compiler can be installed at a workspace root. Install dependencies once; `build` and `run` do not invoke npm.

Return a Lua table, for example `return { entry = "main.fnl" }`. The [project configuration reference](https://horv.co/phase8/package.html#config-reference) lists every field, its default and the available tool overrides.

A project can build without a processor. When configured, a processor reads generated PICO-8 Lua and writes processed PICO-8 Lua before phase8 packages it. The shrinko8 preset runs an external executable. A custom executable receives ordinary arguments, not a shell command. A failed processor stops the build before the previous cartridge is replaced.

### PNG sprites

For a source entry, set `cartridge = "base.p8"` to keep that cart's asset sections and replace its code. A native `.p8` entry is its own base. Without a base, the sprite sheet starts empty. Phase8 never uses the release output as an implicit input. `phase8 build`, `phase8 run` and `phase8 dev` use these rules. `phase8 run FILE` ignores the manifest.

`assets` is an optional Lua list with no gaps. Each entry names a PNG relative to the project file. Use unique names starting with a lowercase letter, followed by lowercase letters, digits or underscores. Lua keywords are not valid names.

```lua
assets = {
  { name = "hero", file = "hero.png", at = 16 },
  {
    name = "tiles",
    file = "tiles.png",
    region = {0, 0, 32, 16},
    tile = {16, 16},
  },
}
```

`region = {x, y, w, h}` selects a rectangle in pixels from the top left of the PNG. Omit it to use the whole image. Set `tile` to an integer for square tiles or `{w, h}` for rectangular tiles. Without `tile`, `sprites.hero` is a single sprite index. With `tile`, `sprites.tiles` is a list of indices in row order, left to right. Use `sprites.tiles[1]` in Lua or `sprites.tiles[0]` with a typed TypeScript array. The built cart defines `sprites` as a lexical local before the game code. No module import is needed.

The sheet is 128 by 128 pixels on an 8 by 8 pixel grid. Each tile dimension must be a multiple of 8 and divide the selected region evenly. `at` pins the whole region at a sprite index (0 to 255) without wrapping. Phase8 reserves pinned regions first, then packs the remaining tiles in list order into the first free rectangles.

Automatic placement skips drawn cells, flagged sprites and sprites referenced by nonzero map entries. If the base contains map rows, it also skips sprites 128 to 255 because they share memory with the lower map. An explicit collision is an error. Set `replace = true` only with `at` to overwrite protected base cells. This can change shared map data. Two imports can never overlap, even with `replace`.

Pixels with alpha below 128 become transparent (palette index 0). All other pixels use the nearest RGB color among the standard palette indices 1 to 15. Distance is the sum of squared RGB differences, with the lowest index winning ties. Even opaque black maps to a nonzero index. A warning gives the number of off-palette pixels remapped and partially transparent pixels thresholded for each affected PNG.

To print editor declarations for the configured entry language, run this from the project:

```sh
phase8 types
```

A single sprite is a number. A tiled sheet is a list of numbers. The command reads names and shapes from the manifest without decoding PNGs or writing a cartridge. See [Sprite names in your editor](https://horv.co/phase8/package.html#sprite-types) for setup. Fennel's editor can recognize the `sprites` global but does not check its fields. The declarations do not belong in the runtime bundle.

PNG import needs Python 3.11 or later with Pillow, or uv. Code-only builds have no image tool dependency. See the [working Kenney example](../examples/kenney-assets) and its [CC0 art license](../examples/kenney-assets/License.txt).

## Development reload

`phase8 dev` reads `entry` from the nearest `phase8.config.lua`, just like `phase8 build` and `phase8 run`. Changing `entry` selects the new file on the next rebuild. `phase8 dev ENTRY` overrides the entry and looks for configuration above the entry directory. It watches that project (otherwise the entry directory), configured module roots and native `#include` files. It polls file metadata, including creation and removal, and waits for saves to settle. It skips dependency caches, editor swap files and the configured release cart. A text `.p8` entry keeps its asset sections. A `.pico.lua` entry does not pass through the standard Lua compiler. Compiler output and the configured Lua processor still run for source projects.

For PICO-8, each successful build publishes a numbered temporary cart in a private cart root. A development-only hook polls from `_draw` or `flip()` and uses PICO-8's `load()` to switch carts. This resets Lua state, not the window. Acknowledgement means the new cart started, not that every callback succeeded. Paused carts, loops that never yield and carts too large for the hook can miss the acknowledgement. After six seconds without a reload acknowledgement, phase8 restarts the newest development cart. Once it starts, later saves use the same window again. If a fresh launch also misses its acknowledgement, phase8 runs the clean cart for that build and retries live reload on the next save. FAKE-08 and custom player commands use restarts from the outset. The temporary carts are removed when the session ends. The player uses your normal PICO-8 settings and save data. Programs that switch to sibling carts or rely on files in the normal PICO-8 cart root should also be tested outside dev mode.

On licensed PICO-8 0.2.7, replacing the running cartridge did not trigger a reload with `-watch`. In a `serial()` probe, channel `0x806` read an initial byte from `-i` and `0x807` echoed it through `-o`; a byte appended to the regular input file after EOF was not received. This is why phase8 does not use a growing input file as a reload signal. Unlike [jspicl's reload method](https://github.com/jspicl/jspicl/blob/main/packages/docs/reference/cli.md), the cart does not reserve a persistent data slot. Neither keyboard simulation nor window activation is required.

## Standard Lua source syntax

Input is Lua source, whether handwritten or generated by another compiler. The parser recognizes Lua 5.1 through 5.5 syntax, including hexadecimal floats, bitwise operators, local variable attributes, `global` declarations and named variadic parameters. Recognizing the syntax does not imply the console can execute it: for example, a `<close>` variable produces a compile error.

## Module loading

For `require("a.b")`, phase8 searches the entry directory and then each `--path` directory in order. Within each directory it tries `a/b.lua`, then `a/b/init.lua`. A missing module, a circular import or a `require` argument that is not a string literal produces a compile error.

The compiler emits dependencies before the modules that use them. Each module runs once inside its own function, so its locals stay private and its `return` supplies the imported value. Bundled modules each use one local in the outer chunk.

The cartridge entrypoint exports four callback names: `_init`, `_update`, `_update60` and `_draw`. Define the functions at the top level, using those exact names. For example:

```lua
local function _draw()
  cls(1)
end
```

Phase8 recognizes named functions and assignments of function literals, including a local declaration followed by a function definition. It emits the hook directly, without a registration call or wrapper. A local `_ENV` that would redirect the exported name is a compile error. Only the entrypoint gets this treatment. Local helpers, nested functions, table methods and required modules do not become cartridge callbacks. Ordinary Lua globals remain globals; use `local` for private Lua state. Native `.pico.lua` and `.p8` inputs bypass this compiler step.

Phase8 removes a final `return` from the entry chunk. A frontend's `return _draw` is silent. A return such as `return finish()` warns because the call will not run. Other returns from the entry chunk are errors. Returns inside functions are unaffected.

## Operators and declarations

| Lua source | PICO-8 output or diagnostic |
| --- | --- |
| `a // b` | `a \ b` (floor division). |
| `a ~ b` | `a ^^ b` (bitwise XOR). |
| `local x <const>` or `local <const> x` | `local x`. |
| `<close>` | Compile error. PICO-8 has no to-be-closed variables. |
| `global x = e` | `x = e`. Bare declarations such as `global x` and `global *` emit no code. |
| `function f(a, ...args)` | `function f(a, ...)` with a local `args = pack(...)`. `args.n` holds the argument count. |

## Library calls

These mappings apply to names from the standard library, not local variables that happen to have the same name. If a file declares `local math`, phase8 leaves calls on that table alone.

| Lua source | PICO-8 equivalent |
| --- | --- |
| `math.floor`, `math.ceil`, `math.abs`, `math.sqrt` | `flr`, `ceil`, `abs`, `sqrt` |
| `math.min(a, b)`, `math.max(a, b)` | `min(a, b)`, `max(a, b)`. Three or more explicit arguments become nested calls. |
| `table.pack`, `table.unpack` | `pack`, `unpack` |
| `table.insert(t, v)` | `add(t, v)` |
| `table.insert(t, i, v)` | `add(t, v, i)` |
| `table.remove(t [, i])` | `deli(t [, i])` |
| `table.create(...)` | An empty table. PICO-8 does not use capacity hints. |
| `tostring`, `tonumber` | `tostr`, `tonum` |
| `string.sub`, `string.byte`, `string.char` | `sub`, `ord`, `chr` |
| `table.concat` | Compile error unless `--shims` is set. |

Phase8 reports an error for `_G`, the `io`, `os`, `debug`, `package`, `bit32` and `utf8` libraries, and the globals `pcall`, `xpcall`, `dofile`, `loadfile` and `loadstring`. It also rejects `string.match`, `string.gsub`, `string.find`, `string.gmatch` and `string.format`. Absence from this list does not make a desktop API available on PICO-8.

Numeric literals outside the console's signed 16.16 range produce a warning. References to `math.sin`, `math.cos` and `math.atan` also produce a warning: Lua measures angles in radians and PICO-8 uses turns.

See [compatibility notes](compatibility.md) for differences that affect game behavior, the [AST reference](ast.md) for parser output, and the [test guide](../tests/README.md) for how to verify the compiler.
