# Test phase8

From the repository root, install the pinned tools with [mise](https://mise.jdx.dev/). You also need Git, make and C/C++ compilers.

```sh
mise trust && mise install
mise run check
```

`check` runs the formatter check, linters and unit tests. It also checks that `dist/phase8.lua` matches the Fennel source. After changing the compiler, run `mise run build` to regenerate that file.

## Build and run cartridges

```sh
mise run e2e
mise run fake08
mise run editor-check
```

`e2e` compares the Fennel compiler with the shipped Lua executable, including a run outside the checkout with empty Lua module paths. It packages the [language examples](../examples/) and checks their drawing calls in z8lua. The [operator fixture](fixtures/operators/main.lua) compares results against standard Lua only where the two number formats agree. If `pico8` is on PATH, the [runtime fixture](fixtures/runtime/) runs on licensed PICO-8. Otherwise it runs in z8lua. The TypeScript tests need npm registry access or a populated cache.

`fake08` runs the carts themselves without a display or a PICO-8 license. It checks pixels for both bounces of the ball, sends button input in Beacon Run and reads the results of the [fixed point probes](fixtures/fixedpoint/main.lua) from the screen. It also plays an upstream cart that phase8 did not compile. These checks do not measure audio or timing.

The first replay builds the FAKE-08 libretro core from the revision in `mise.toml`. Set `FAKE08_SRC` to reuse a clean checkout at that revision, or `JOBS` to limit parallel compilation.

`editor-check` checks the declarations for buttons and imported sprites with the supported language tools.

## Reproduce a failure

Keep the generated carts and print the temporary directory:

```sh
KEEP_WORK=1 mise run e2e
```

To stop after generating compiler inputs, run `KEEP_WORK=1 mise exec -- bash tests/e2e.sh --fixtures-only`. For a replay failure, use `KEEP_WORK=1 mise run fake08`.

To test only project discovery and builds, or only reloads with a recording player:

```sh
mise exec -- bash tests/project.sh
mise exec -- bash tests/dev.sh
```

With licensed PICO-8, the following tests check that three carts run in one player process and that a save after a runtime error recovers. Set `PICO8` to the executable if it is outside `/Applications/PICO-8.app`.

```sh
mise exec -- bash tests/dev-runtime.sh
mise exec -- bash tests/dev-recovery.sh
```
