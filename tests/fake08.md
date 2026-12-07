# Replay packaged carts

Run `mise run fake08`. The first run fetches FAKE-08 and its z8lua submodule and builds the libretro core. You need Git, make and C/C++17 compilers. No display, SDL, RetroArch or PICO-8 license is needed.

The headless frontend sends joypad input and reads RGB565 frames. It checks three baseline carts and the seven language examples:

* **Beacon Run** is compiled by the shipped phase8 CLI and packaged by shrinko8. The test holds right for four frames, collects the beacon, releases right and moves left. It checks the pixels for the player, beacon and score at each step.
* **Fixed point** runs the [eight compatibility probes](fixtures/fixedpoint/main.lua) in a packaged cart. Each passing result must light its own green pixel.
* **Buzzsaw Cat** is the upstream `carts/ld45.p8` by dps2004. The test checks the intro sprite on frame 16. This is an emulator smoke test; phase8 does not compile this cart.

* **Bouncing ball** runs once for each language starter. On each sampled frame, the test reads the center row of the screen, checks the width and colors of the ball, and verifies that it moves two pixels at a time and reverses at both endpoints.

Mise pins the emulator revision. The checkout is cached under `${XDG_CACHE_HOME:-$HOME/.cache}/phase8/fake-08/`. Set `FAKE08_SRC` to reuse a clean checkout at that revision, `JOBS` to limit parallel compilation or `KEEP_WORK=1` to keep the carts and replay executable. Each replay has a 30 second timeout.

The replays were verified on arm64 macOS. They check selected frames, not audio, timing or licensed PICO-8 memory use.
