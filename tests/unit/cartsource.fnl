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
  (assert (not (pcall get-source "local x = 1" "broken.p8")))
  (assert (not (pcall get-source
                      "pico-8 cartridge // http://www.pico-8.com\n__gfx__\n01"
                      "empty.p8"))))
