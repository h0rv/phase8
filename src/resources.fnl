;; Read only named files at compiler-build time. The installed dispatcher can
;; unpack them without knowing the rock tree, Lua version or checkout layout.
(macro resources []
  (let [files {}]
    (each [lang names (pairs {:lua "main.lua"
                              :pico8 "ball.p8"
                              :teal "main.tl tlconfig.lua"
                              :fennel "main.fnl"
                              :moonscript "main.moon"
                              :yuescript "main.yue"
                              :typescript "main.ts package.json package-lock.json tsconfig.json"
                              :luau "main.luau darklua.json"})]
      (let [dir (.. "examples/" lang)
            manifest (.. names " phase8.config.lua")]
        (tset files dir manifest)
        (each [name (manifest:gmatch "%S+")]
          (let [path (.. dir "/" name)]
            (with-open [f (assert (io.open path :rb))]
              (tset files path (f:read :a)))))))
    (each [_ path (ipairs ["bindings/lua/pico8.lua"
                           "bindings/lua/phase8.config.d.lua"
                           "bindings/fennel/phase8.lua"
                           "bindings/luau/pico8.d.luau"
                           "bindings/teal/pico8.d.tl"
                           "bindings/typescript/pico8.d.ts"
                           "completions/phase8.bash"
                           "completions/_phase8"
                           "completions/phase8.fish"])]
      (with-open [f (assert (io.open path :rb))]
        (tset files path (f:read :a))))
    files))

(resources)
