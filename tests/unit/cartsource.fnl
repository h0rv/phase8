(local {: get-source} (require :src.cartsource))
(fn []
  (let [s "print(1)\r\n"
        (raw start) (get-source s "game.lua")]
    (assert (= s raw))
    (assert (= start 1))
    (let [p8 (.. "pico-8 cartridge // http://www.pico-8.com\r\nversion 42\r\n__gfx__\r\n00\r\n__lua__\r\n"
                 s "__meta:name__\r\nhello\r\n")
          (section line) (get-source p8 "game.p8")]
      (assert (= section s))
      (assert (= line 6))))
  (assert (= (get-source "pico-8 cartridge // http://www.pico-8.com\nversion 42\n__lua__"
                         "empty.p8") ""))
  (each [_ [input file reason] (ipairs [["local x = 1"
                                         "broken.p8"
                                         "missing PICO-8 text cartridge header"]
                                        ["pico-8 cartridge // http://www.pico-8.com\n__gfx__\n01"
                                         "empty.p8"
                                         "cartridge has no __lua__ section"]
                                        ["\137PNG"
                                         "game.p8"
                                         "expected a text .p8 cartridge, not a PNG"]
                                        ["x\0y"
                                         "game.lua"
                                         "expected text input"]])]
    (local (ok err) (pcall get-source input file))
    (assert (and (not ok) (= err (.. file ":1:1: error: " reason)))
            (tostring err))))
