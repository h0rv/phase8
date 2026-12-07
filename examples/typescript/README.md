# TypeScript bouncing ball

From the repository root, run `mise run cart examples/typescript/main.ts ball.p8`. Open `ball.p8` in PICO-8. The build uses Node and npm to install the locked TypeScriptToLua compiler in a temporary directory. Nothing is installed globally.

To inspect the intermediate Lua, run `npm ci` and `npx --no-install tstl -p tsconfig.json` from this directory. Keep the entry file a script without imports or exports so its three hook functions are global. The declarations in `pico8.d.ts` use `this: void` to avoid passing a receiver to PICO-8 drawing functions. The example does not require a JavaScript runtime library.
