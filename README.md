<img src="assets/phase8-lockup.png" width="264" alt="phase8">

# Lua for PICO-8

phase8 is a Lua toolchain for PICO-8.

[Read the documentation](https://horv.co/phase8/).

## Install and run

With Git and LuaRocks for Lua 5.4 or 5.5 installed, run this from any directory:

```sh
luarocks install https://raw.githubusercontent.com/h0rv/phase8/main/phase8-scm-1.rockspec
```

To compile standard Lua to PICO-8 Lua (also called P8 Lua), run this from your game directory:

```sh
phase8 main.lua -o game.pico.lua
```

This command takes Lua source. For a Fennel, Teal, MoonScript, YueScript, Luau or TypeScript game, set the source file as the [project entry](#build-a-project). Phase8 runs its compiler for you.

Define `_init`, `_update`, `_update60` or `_draw` at the top level of your entry file. Phase8 exposes those functions to the console. Local helpers and callbacks inside imported modules stay private.

Phase8 includes the modules your game imports by name. Add another module directory with `--path DIR`. Native libraries and desktop APIs aren’t available on the console; see the [compatibility notes](docs/compatibility.md).

## Start from a PICO-8 cartridge

```sh
phase8 game.p8 -o main.lua
```

This extracts the cartridge’s Lua section and translates PICO-8 syntax. It keeps console calls such as `spr()` and `btn()`. A `.pico.lua` input also selects this direction. For native source named `game.lua`, use `phase8 --to-lua game.lua -o main.lua`.

## Build a project

Save this as `phase8.config.lua` in the game directory:

```lua
return {
  entry = "main.fnl",
  output = "build/game.p8",
  processor = { preset = "shrinko8" },
  stats = true,
}
```

From the game directory or any directory inside it, `phase8 build` writes `build/game.p8`. `phase8 run` builds and opens it. Only `entry` is required. This example uses external shrinko8 for minification and token counts. Install it once with `uv tool install shrinko`. See the [configuration reference](https://horv.co/phase8/package.html#config-reference) for all settings and custom commands.

## Import PNG sprites

Add an `assets` list to `phase8.config.lua`:

```lua
return {
  entry = "main.lua",
  assets = {
    { name = "hero", file = "hero.png" },
    { name = "coins", file = "coins.png", tile = 8 },
  },
}
```

Draw an 8 by 8 hero with `spr(sprites.hero, x, y)` or the first coin with `spr(sprites.coins[1], x, y)`. Phase8 converts the colors, packs the tiles and reloads changed PNGs during `phase8 dev`. PNG imports need Python with Pillow or uv. See the [sprite guide](https://horv.co/phase8/package.html#sprites) and the [playable Kenney Tiny Dungeon example](examples/kenney-assets).

## Package a cartridge

To package compiled Lua without a project file, run [shrinko8](https://github.com/thisismypassport/shrinko8) directly:

```sh
shrinko8 game.pico.lua game.p8
```

## Run a game

The [bouncing ball example](https://horv.co/phase8/ball.html) shows the same game in each language. The [language guides](https://horv.co/phase8/languages.html) have compiler settings and PICO-8 declarations. Install Bash and either the [FAKE-08 desktop player](https://github.com/jtothebell/fake-08) or licensed PICO-8. Run your game from the folder where you saved the files. For example, with Teal installed:

```sh
phase8 run main.tl
```

On macOS, phase8 finds `PICO-8.app` in `~/Applications` or `/Applications`. You can also put `pico8` or `FAKE08` on PATH, or set `PICO8` or `FAKE08` to the player executable. To use another player, set `PHASE8_PLAYER` to an executable that accepts one cartridge path. The runner opens a temporary cartridge. Close the player, edit the source and repeat the command to try the change. For a game written in standard Lua, you do not need a frontend compiler.

## Reload on save

```sh
phase8 dev
```

Like `phase8 build` and `phase8 run`, `phase8 dev` uses the entry in the nearest `phase8.config.lua`. Save in your editor to rebuild and restart the game in the same PICO-8 window. For native code, use `phase8 dev main.pico.lua` or `phase8 dev game.p8`. Build errors and token counts appear in the terminal. Dev mode uses shrinko8 (`uv tool install shrinko`). See [Reload on save](https://horv.co/phase8/tools.html#dev) for Neovim and player fallback behavior.

## Develop phase8

The [native PICO-8 Lua cartridge](examples/pico8/ball.p8) runs without phase8. Each starter draws the same yellow ball and bounces it across the screen. Choose [Lua](examples/lua), [Teal (typed Lua)](examples/teal), [Fennel](examples/fennel), [MoonScript](examples/moonscript), [YueScript](examples/yuescript), [TypeScript](examples/typescript) or [Luau](examples/luau).

From a checkout, install [mise](https://mise.jdx.dev/) and your system’s C/C++ build tools. To build and package the Teal example:

```sh
mise trust && mise install
mise run cart examples/teal/main.tl ball.p8
```

Open `ball.p8` in PICO-8. Run `mise run serve` for a guide to each starter and separate pages on modules, cartridge size and runtime limits.

| Command | Purpose |
| --- | --- |
| `mise run fmt` | Format the Fennel code. |
| `mise run build` | Rebuild `dist/phase8.lua`. |
| `mise run check` | Check formatting, lint, unit tests and the shipped build. |
| `mise run e2e` | Compile and test the language examples. |
| `mise run fake08` | Replay packaged cartridges in FAKE-08. |
| `mise run serve` | Preview the documentation at `http://127.0.0.1:8000`. |

See the [test guide](tests/README.md) and [compiler spec](docs/SPEC.md) for details.
