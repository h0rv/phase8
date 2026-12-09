<img src="assets/phase8-lockup.png" width="264" alt="phase8">

# Lua for PICO-8

Phase8 builds a PICO-8 cartridge from Lua, Fennel, Teal, MoonScript, YueScript, TypeScript or Luau. You can also build native PICO-8 Lua. [Compare the same bouncing ball](https://horv.co/phase8/ball.html) in each language.

## Build your first cart

Install with Homebrew:

```sh
brew install h0rv/tap/phase8
```

Homebrew installs Lua and the Bash, Zsh and Fish completions. For an existing LuaRocks setup, see the [installation guide](https://horv.co/phase8/#install).

Create a Lua game and build it:

```sh
mkdir ball
cd ball
phase8 init lua
phase8 build
```

Edit `main.lua` to change the ball. `phase8.config.lua` names the entry file. `game.p8` is the built cartridge. For a different language, use `phase8 init LANGUAGE` in a new directory. The [language guide](https://horv.co/phase8/languages.html) lists the compiler each starter needs. For TypeScript, run `npm ci` after `phase8 init typescript`.

With [PICO-8 or FAKE-08](https://horv.co/phase8/package.html#player) installed, build and play:

```sh
phase8 run
```

To rebuild when you save, install shrinko8 once and start the watcher:

```sh
uv tool install shrinko
phase8 dev
```

`button.left`, `palette.red` and `screen.width` compile to numbers without an import. Run `phase8 editor` for completion in your game source. Shell completion for the CLI is separate.

## Sprites and sound

The [treasure hunt](examples/kenney-assets/) imports Kenney's PNG sprites and keeps its sounds in `audio.p8`. It draws the 16 by 16 knight with `spr(sprites.hero, 8, 8, 2, 2)`. See [Sprites and sound](https://horv.co/phase8/package.html#assets) to add art to your own game.

## Convert Lua or an existing cartridge

Compile standard Lua to PICO-8 Lua:

```sh
phase8 main.lua -o game.pico.lua
```

Extract the code from a text cartridge as standard Lua:

```sh
phase8 game.p8 -o main.lua
```

Console calls such as `spr()` stay intact. See the [compatibility notes](docs/compatibility.md) for differences in arithmetic and library calls.

## Develop phase8

The [test guide](tests/README.md) covers contributor setup and checks. The [compiler reference](docs/SPEC.md) describes the generated code. To preview the website after installing the contributor tools, run `mise run serve`.
