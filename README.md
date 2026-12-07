<img src="assets/phase8-lockup.png" width="264" alt="phase8">

# Lua for PICO-8

Write a game in standard Lua and compile it for PICO-8. Phase8 accepts handwritten Lua or the Lua output of another compiler.

## Install and run

Install the CLI from this checkout with LuaRocks for Lua 5.4 or 5.5:

```sh
luarocks make phase8-scm-1.rockspec
phase8 main.lua -o game.pico.lua
```

`main.lua` is your entry file. See the one-file clock starters for [`_init`, `_update` and `_draw` in Lua](examples/lua/main.lua), [Teal (typed Lua)](examples/teal/main.tl), [Fennel](examples/fennel/main.fnl) and [MoonScript](examples/moonscript/main.moon). For the last three, compile to Lua first, then run phase8.

Phase8 includes the modules your game imports by name. Add another module directory with `--path DIR`. Native libraries and desktop APIs aren’t available on the console; see the [compatibility notes](docs/compatibility.md).

## Count and package with shrinko8

Phase8 leaves its output unminified. A `.p8` cartridge is the file you open in PICO-8. To build one with the separate [shrinko8](https://github.com/thisismypassport/shrinko8) tool:

```sh
shrinko8.py game.pico.lua game.p8 --lint --minify-safe-only --input-count --count
```

Compare the input and output counts against PICO-8’s 8,192-token limit. To inspect code size without changing the file, run `shrinko8.py game.pico.lua --count`.

## Develop and run the examples

From a checkout, install [mise](https://mise.jdx.dev/) and your system’s C/C++ build tools, then run `mise trust && mise install`. The `cart` task runs the appropriate frontend, phase8 and shrinko8 in sequence:

```sh
mise run cart tests/fixtures/teal/main.tl bounce.p8
```

| Command | Purpose |
| --- | --- |
| `mise run fmt` | Format the Fennel code. |
| `mise run build` | Rebuild `dist/phase8.lua`. |
| `mise run check` | Check formatting, lint, unit tests and the shipped build. |
| `mise run e2e` | Compile and test the language examples. |
| `mise run fake08` | Replay packaged cartridges in FAKE-08. |
| `mise run serve` | Preview the documentation at `http://127.0.0.1:8000`. |

See the [test guide](tests/README.md) and [compiler spec](docs/SPEC.md) for details.
