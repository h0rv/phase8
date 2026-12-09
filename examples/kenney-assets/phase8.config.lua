return {
  entry = "game.lua",
  cartridge = "audio.p8",
  assets = {
    {
      name = "tiles",
      file = "tiles.png",
      region = { 96, 112, 32, 16 },
      tile = 16,
    },
    { name = "hero", file = "hero.png" },
  },
}
