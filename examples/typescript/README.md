# TypeScript bouncing ball

From the repository root, run `mise run cart examples/typescript/main.ts ball.p8`. Open `ball.p8` in PICO-8. The build uses Node and npm to install the locked TypeScriptToLua compiler in a temporary directory. Nothing is installed globally.

To inspect the intermediate Lua, run `npm ci` and `npx tstl` from this directory. Keep the entry file a script without imports or exports so its three hook functions are global. The [TypeScript setup guide](https://horv.co/phase8/guide-typescript.html) includes the full console declarations and compiler settings. The example does not require a JavaScript runtime library.
