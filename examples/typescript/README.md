# TypeScript bouncing ball

## One-time setup

Install [phase8](https://horv.co/phase8/), Node.js and npm. To play the cartridge, also install a [player](https://horv.co/phase8/tools.html#player). From this directory, install the locked compiler:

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

Keep `main.ts` a script without imports or exports so its three callback functions are global. The [TypeScript setup guide](https://horv.co/phase8/guide-typescript.html) explains the console declarations and compiler settings. The example does not require a JavaScript runtime library.
