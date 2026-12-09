(local {: compile} (require :src.bundler))

(fn test []
  (local root (os.tmpname))
  (os.remove root)
  (assert (os.execute (string.format "mkdir -p %q" (.. root "/lib/pkg"))))

  (fn save [name text]
    (let [f (assert (io.open (.. root "/" name) :w))]
      (assert (f:write text))
      (assert (f:close))))

  (local main (.. root "/game.lua"))
  (local opts {:paths [(.. root "/lib")]})

  (fn rejects [src fragment]
    (save "game.lua" src)
    (let [(ok err) (pcall compile main opts)]
      (assert (and (not ok) (err:find fragment 1 true)
                   (err:match ":%d+:%d+: error:")) (tostring err))))

  (fn read-back [name]
    (let [f (assert (io.open (.. root "/" name) :r))
          data (f:read :a)]
      (f:close)
      data))

  (fn cli [args]
    (let [(ok _ status) (os.execute (string.format "lua dist/phase8.lua %s >%q 2>%q"
                                                   args (.. root "/stdout")
                                                   (.. root "/stderr")))]
      (if ok 0 status)))

  (fn suite []
    (save "lib/pkg/init.lua" "local v=require 'leaf'\nreturn v+1")
    (save "lib/leaf.lua" "local _m_pkg=1\nreturn _m_pkg")
    (save "game.lua"
          "local p=require 'pkg'\nlocal l=require 'leaf'\nfunction _init() return p+l end\nreturn 1")
    (let [(out warnings) (compile main opts)
          (_ count) (out:gsub "= %(function%(%)" "")
          env {}]
      (assert (= count 2) out)
      (assert (= (length warnings) 0))
      ((assert (load out "bundle" :t env)))
      (assert (= (env._init) 3))
      (assert (= out (compile main opts))))
    (save "game.lua" "(print)('hello')\nlocal f=require 'leaf'")
    (let [printed []
          env {:print (fn [s] (table.insert printed s))}]
      ((assert (load (compile main opts) "boundary" :t env)))
      (assert (= (. printed 1) "hello")))
    (save "lib/name.lua" "local n=...; return n")
    (save "game.lua" "local n=require 'name'; function _draw() return n end")
    (let [env {}]
      ((assert (load (compile main opts) "module-dots" :t env)))
      (assert (= (env._draw) "name")))
    ;; Both pkg and pkg.init resolve to the same file. A module executes once
    ;; even if imported under two names from different parts of the graph.
    (save "lib/pkg/init.lua" "runs=(runs or 0)+1; return {runs}")
    (save "game.lua"
          "local a=require 'pkg'; local b=require 'pkg.init'; function _draw() return a==b and runs end")
    (let [env {}]
      ((assert (load (compile main opts) "alias" :t env)))
      (assert (= 1 (env._draw))))
    ;; Test the shim's default bounds, separator, empty range and name hygiene.
    (save "game.lua"
          "local _p8_concat=3; function _draw() local t={'x','y','z'}; return table.concat(t)..table.concat(t,':',2,3)..table.concat(t,',',3,2).._p8_concat end")
    (let [env {}]
      ((assert (load (compile main {:shims true}) "shim" :t env)))
      (assert (= "xyzy:z3" (env._draw))))
    (save "game.lua" "function _draw() return 3 end")
    (assert (not (string.find (compile main {:shims true}) "concat" 1 true)))
    (save "lib/read.lua" "return function(t) return t['HitPoints'] end")
    (save "lib/data.lua" "return {HitPoints=7}")
    (save "game.lua"
          "local read=require 'read'; local t=require 'data'; function _draw() return read(t) end")
    (let [env {}]
      ((assert (load (compile main {:paths opts.paths :lowercase true})
                     "cross-module" :t env)))
      (assert (= (env._draw) 7)))
    (save "lib/buttons.lua" "return button['x'],button.up")
    (save "game.lua"
          "local x=require 'buttons';button={Left=20};function _draw() return button['Left']+x end")
    (let [env {}
          out (compile main {:paths opts.paths :lowercase true})]
      ((assert (load out "button ownership is per module" :t env)))
      (assert (= (env._draw) 25) out))
    (save "lib/Upper.lua" "return 2")
    (save "game.lua"
          "local Print=require 'Upper'; function _draw() print(Print) end")
    (let [printed []
          env {:print (fn [x] (table.insert printed x))}
          out (compile main {:paths opts.paths :lowercase true})]
      (assert (not (out:match "%u")))
      ((assert (load out "lowercase" :t env)))
      (env._draw)
      (assert (= (. printed 1) 2)))
    (rejects "local p=require(x)" "dynamic require")
    (rejects "return require(x)" "dynamic require")
    (rejects "local p=require 'missing'" "module not found")
    ;; Verify the public process contract, not just in-memory exceptions.
    (let [args (string.format "%q --path %q --path %q -o %q" main
                              (.. root "/empty") (.. root "/lib")
                              (.. root "/out.lua"))]
      (save "out.lua" "previous output")
      (save "game.lua" "-- line one\n  local t=require 'missing'")
      (assert (= 1 (cli args)))
      (assert (= "" (read-back "stdout")))
      (assert (= "previous output" (read-back "out.lua")))
      (assert (= (read-back "stderr")
                 (.. main ":2:11: error: module not found: missing\n")))
      (save "game.lua" "local score=require 'Upper'\nreturn score")
      (assert (= 0 (cli args)))
      (assert (= (read-back "stderr") ""))
      (assert (string.find (read-back "out.lua") "local _m_Upper" 1 true))
      (save "game.lua" "return finish()")
      (assert (= 0 (cli args)))
      (assert (= (read-back "stderr")
                 (.. main
                     ":1:1: warning: the cartridge ignores this final return; its expression will not run\n"))))
    (rejects "if true then return 1 end" "non-trailing return")
    (save "lib/pkg/init.lua" "return require 'leaf'")
    (save "lib/leaf.lua" "return require 'pkg'")
    (rejects "local p=require 'pkg'" "circular import")
    (save "game.lua" "local X=require(path)\nlocal x=X\nprint(X,x)")
    (let [out (compile main {:no_bundle true :lowercase true})]
      (assert (out:find "require(path)" 1 true))
      (assert (out:match "print%(x_%d+,x%)"))))

  (let [(ok err) (pcall suite)]
    (os.execute (string.format "rm -rf %q" root))
    (assert ok err)))

test
