<img src="assets/phase8-lockup.png" width="264" alt="phase8">

# Lua for PICO-8

Phase8 is a Lua toolchain for PICO-8. Write your game in Lua, Fennel, Teal, MoonScript, YueScript, TypeScript or Luau. See the [language guides](https://horv.co/phase8/languages.html) for setup and the [bouncing ball comparison](https://horv.co/phase8/ball.html) for examples.

## Install

With Git and LuaRocks for Lua 5.4 or 5.5 installed:

```sh
luarocks install https://raw.githubusercontent.com/h0rv/phase8/main/phase8-scm-1.rockspec
```

## Build a project

Save `phase8.config.lua` in your game directory. Set `entry` to your source file:

```lua
return { entry = "main.fnl" }
```

Write `game.p8`:

```sh
phase8 build
```

Build and play with [PICO-8 or FAKE-08](https://horv.co/phase8/package.html#player):

```sh
phase8 run
```

To reload on save, install shrinko8 once:

```sh
uv tool install shrinko
```

Start a development session:

```sh
phase8 dev
```

Define callbacks such as `_draw` at the top level of the entry file. Use [button names](https://horv.co/phase8/package.html#buttons) to read input without typing PICO-8 glyphs. See the [project guide](https://horv.co/phase8/package.html#project) for build settings and the [reload guide](https://horv.co/phase8/package.html#dev) for working without a project file.

## Sprites and sound

The [Tiny Dungeon example](examples/kenney-assets) imports Kenney's CC0 PNGs and keeps its music and sound effects in an editable PICO-8 cartridge. Draw the 16 by 16 knight with:

```lua
spr(sprites.hero, 8, 8, 2, 2)
```

The [sprites and sound guide](https://horv.co/phase8/package.html#assets) includes the files and [optional editor setup](https://horv.co/phase8/package.html#sprite-types).

## Convert Lua or an existing cartridge

Compile standard Lua to PICO-8 Lua (also called P8 Lua):

```sh
phase8 main.lua -o game.pico.lua
```

Extract editable Lua from a text cartridge:

```sh
phase8 game.p8 -o main.lua
```

Console calls such as `spr()` stay intact. See the [compatibility guide](https://horv.co/phase8/compatibility.html) for PICO-8 arithmetic and cartridge limits.

## Develop phase8

From a checkout, install [mise](https://mise.jdx.dev/) and your system's C/C++ build tools. Set up the contributor tools:

```sh
mise trust && mise install
```

Rebuild the compiler and run the checks:

```sh
mise run build
mise run check
mise run e2e
```

See the [test guide](tests/README.md) and [compiler spec](docs/SPEC.md). To preview the documentation locally:

```sh
mise run serve
```
