<img src="assets/phase8-lockup.png" width="264" alt="phase8">

# Lua for PICO-8

Phase8 is a CLI that translates standard Lua to PICO-8 Lua. It resolves static `require` calls and bundles the modules into one source file. The input can be handwritten Lua or the output of another compiler.

## Install and run

Install from the project rockspec with LuaRocks for Lua 5.4 or 5.5:

```sh
luarocks install https://raw.githubusercontent.com/h0rv/phase8/main/phase8-scm-1.rockspec
phase8 main.lua -o game.pico.lua
```

`main.lua` is your entry file. Define the PICO-8 hooks there. A call to `require("game.physics")` includes `game/physics.lua` or `game/physics/init.lua` relative to the entry directory. Use `--path DIR` to add a module directory. Only Lua source that can run on PICO-8 can be bundled; native libraries and desktop APIs are not provided. See the [compatibility notes](docs/compatibility.md).

To use [Fennel](tests/fixtures/fennel), [Teal](tests/fixtures/teal) or [MoonScript](tests/fixtures/moon), compile the game and its dependencies to Lua first. Phase8 runs **after** the language compiler. The standalone [phase8.lua](dist/phase8.lua) is the same CLI and can also be run with `lua dist/phase8.lua`.

## Count and package with shrinko8

Phase8 leaves its output unminified. To produce a cartridge with the separate [shrinko8](https://github.com/thisismypassport/shrinko8) tool:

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
