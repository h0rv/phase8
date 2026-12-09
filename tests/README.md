# End to end checks

From the repository root:

```sh
mise install
mise run build
mise run e2e
mise run fake08
```

Mise pins the toolchain in `mise.toml`. The TypeScript starter uses npm to install TypeScriptToLua from its lockfile into a temporary directory. That build needs registry access or a populated npm cache.

The suite packages each of the seven [language examples](../examples/) and runs the extracted cart code through z8lua. It checks the drawing calls across two round trips and a restart. The separate FAKE-08 replay checks the rendered pixels on both bounces.
 The suite compiles the same two-module bouncing game from [Teal](fixtures/teal), [Fennel](fixtures/fennel) and [MoonScript](fixtures/moon). It checks the positions through two bounces and a restart. It also builds a [plain Lua 5.5 game](fixtures/runtime) and generates four stress modules with 42 live locals each.

The suite runs each fixture through the Fennel source and the standalone Lua compiler. It compares their output and checks that a fresh compiler build matches the shipped file. It runs the standalone compiler outside the repository with empty Lua module search paths.

For every cart, shrinko8 must report no lint errors and fewer than 4,096 tokens. Two carts must match handwritten references after packaging. The stress check counts the module wrappers and local bindings before minification.

## Project builds

Check project discovery, compiler settings and preservation of the last good cartridge:

```sh
mise exec -- bash tests/project.sh
```

Check sprite and audio calls in all seven source languages, plus sprite declarations in each supported checker:

```sh
mise run editor-check
```

## Development reload

Test file changes and failed builds using a recording player:

```sh
mise exec -- bash tests/dev.sh
```

Test three cart generations in one licensed PICO-8 process. Set `PICO8` to the executable if it is not installed in `/Applications/PICO-8.app`:

```sh
bash tests/dev-runtime.sh
```

Check that a save after a runtime error restarts only the stuck player and that later saves reuse the new window:

```sh
mise exec -- bash tests/dev-recovery.sh
```

## Runtime verification

If you have a licensed copy of PICO-8, put `pico8` on PATH to test the packaged runtime cart directly. Otherwise the suite uses the pinned z8lua interpreter. The test driver supplies the cart API functions and calls `_init`. The cart must print exactly `4109` followed by a newline and request shutdown. A separate [operator fixture](fixtures/operators/main.lua) compares 440 results from z8lua with the same program in standard Lua. The inputs stay within the integer range that both runtimes represent exactly. This comparison does not imply that PICO-8 has Lua's 64-bit integer or floating point semantics.

The [FAKE-08 replay](fake08.md) tests a packaged cart with console input and rendered frames. This is separate from the z8lua tests, which run the generated Lua directly.

## Inspect a failing fixture

Keep the temporary directory and print its path:

```sh
KEEP_WORK=1 mise run e2e
```

To prepare only the frontend inputs:

```sh
KEEP_WORK=1 mise exec -- bash tests/e2e.sh --fixtures-only
```
