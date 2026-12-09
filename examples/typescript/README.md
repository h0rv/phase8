# TypeScript bouncing ball

Install [phase8](https://horv.co/phase8/) and Node.js with npm. From this directory, install the compiler versions in `package-lock.json`, then build `game.p8`:

```sh
npm ci
phase8 build
```

With [PICO-8 or FAKE-08](https://horv.co/phase8/package.html#player) installed, `phase8 run` builds and plays the cart. Neither build command runs npm.

Edit [main.ts](main.ts). Define PICO-8 callbacks such as `_draw` as ordinary functions without `export`. The [compiler settings](tsconfig.json) keep top level variables local in the generated Lua. Phase8 exposes the named callbacks to PICO-8.
