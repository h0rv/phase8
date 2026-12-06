![phase8 logo](assets/lua_pico_8.png)

# phase8

Write PICO-8 games in Lua, Fennel, Teal or MoonScript. Phase8 translates the Lua and bundles imported modules. Shrinko8 packages the cartridge.

## Make a game

Install [mise](https://mise.jdx.dev/) and your system's C/C++ build tools, then run:

```sh
mise trust && mise install
mise run cart tests/fixtures/game/main.lua beacon.p8
```

Open `beacon.p8` in PICO-8. Use left and right to collect the beacon. To make your own game, copy [`main.lua`](tests/fixtures/game/main.lua) and [`steer.lua`](tests/fixtures/game/steer.lua) into a directory and edit them. Define the console hooks in `main.lua`. Import other files with `require("module")`.

The same command accepts `.fnl`, `.tl` and `.moon` entries. Keep each game in its own directory: `cart` compiles sources of the entry's language beneath it. The [Fennel](tests/fixtures/fennel), [Teal](tests/fixtures/teal) and [MoonScript](tests/fixtures/moon) examples each have two files.

## Use just the compiler

With Lua 5.4 or 5.5, no other tools are needed:

```sh
lua dist/phase8.lua main.lua -o game.pico.lua
```

Add search directories with `--path DIR`. Use `--shims` for `table.concat`, `--lowercase` to rename identifiers, or `--no-bundle` to leave imports in place. See the [compatibility notes](docs/compatibility.md) for fixed point arithmetic, memory limits and differences from desktop Lua.

## Work on phase8

| Command | Purpose |
| --- | --- |
| `mise run fmt` | Format the Fennel code. |
| `mise run build` | Rebuild `dist/phase8.lua`. |
| `mise run check` | Check formatting, lint, unit tests and the shipped build. |
| `mise run e2e` | Compile and test the language examples. |
| `mise run fake08` | Replay packaged cartridges in FAKE-08. |
| `mise run serve` | Preview the [landing page](site/) at `http://127.0.0.1:8000`. |

`mise run site` writes the static page and its downloads to `_site/`. See the [test guide](tests/README.md) and [compiler spec](docs/SPEC.md) for details.
