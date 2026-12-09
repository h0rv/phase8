# TypeScript bouncing ball

## One-time setup

Install [phase8](https://horv.co/phase8/), Node.js and npm. To play the cartridge, also install a [player](https://horv.co/phase8/package.html#player). From this directory, install the locked compiler:

```sh
npm ci
```

The included `phase8.config.lua` selects the entry file:

```lua
return { entry = "main.ts" }
```

## Run or build

Run this command from this directory to build `game.p8` and open it in your player:

```sh
phase8 run
```

To write the same `game.p8` here without opening a player, run:

```sh
phase8 build
```

phase8 finds the installed compiler at `node_modules/.bin/tstl`. Neither command needs npm or network access after setup.

Define the callbacks you use as ordinary functions in `main.ts`: `_init`, `_update` (or `_update60` for 60 Hz), and `_draw`. With `noImplicitGlobalVariables` enabled in `tsconfig.json`, TypeScriptToLua emits local Lua functions and local game state. phase8 exposes only the named entry callbacks to the console. You do not need an `export` statement. The [TypeScript setup guide](https://horv.co/phase8/languages.html#guide-typescript) explains the console declarations and compiler settings. The example does not require a JavaScript runtime library.
