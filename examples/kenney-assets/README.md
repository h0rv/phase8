# Treasure hunt

To play, run this command in this directory:

```sh
phase8 run
```

To reload the game when you save the code, art or audio, use this command instead:

```sh
phase8 dev
```

Use the arrow keys to walk onto all three chests. Press the PICO-8 O button to play again. You do not need to download any art to build the cart.

## Sound and music

The first two chests play a short chime with `sfx(0)`. The last chest plays a one-second tune with `music(0)` instead. Both sounds are original to this example. Kenney supplied only the art.

Open `audio.p8` in PICO-8 to edit the sounds. SFX slot 0 holds the chime. Music pattern 0 plays SFX slot 1 on one channel, then stops. Save `audio.p8`, then build the playable cart:

```sh
phase8 build
```

Do not edit `game.p8`, which is the build output.

## Art and license

Kenney released [Tiny Dungeon 1.0](https://kenney.nl/assets/tiny-dungeon) on July 5, 2022 under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The files here come from [Kenney's download on OpenGameArt](https://opengameart.org/content/tiny-dungeon). The [original ZIP](https://opengameart.org/sites/default/files/kenney_tinydungeon.zip) has SHA-256 `c109438ab06f65fd80f9b2686a4cf9c7c11dc64444b47333ec71d602f8bb5fc7`.

The following files are unchanged copies from that archive.

| Local file | File in the ZIP | SHA-256 |
| --- | --- | --- |
| `tiles.png` | `Tilemap/tilemap_packed.png` | `d24e60a41e4ac7a745c0304dfde121143688557f40215f23221c29cfe683825f` |
| `hero.png` | `Tiles/tile_0097.png` | `20915fde756b990f5b0c86fda557a93a6c306373d7c4fc07a1991f4ace3271b4` |
| `License.txt` | `License.txt` | `9f574a2f1f636a3db8a0665ba90212f34e2b5e61ecb533d77c05237766374111` |

`phase8.config.lua` selects a 32 by 16 pixel region of the original sheet starting at (96, 112), measured from the top left. Its two chest tiles are `sprites.tiles[1]` and `sprites.tiles[2]`, in order from left to right. The separate knight image is `sprites.hero`. Each image is 16 by 16 pixels on screen, so the cart draws it with `spr(index, x, y, 2, 2)` in PICO-8's 8 pixel units.
