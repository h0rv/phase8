(local {: lex} (require :src.lexer))
(local {: parse} (require :src.parser))
(local {: emit} (require :src.codegen))
(local {: transform} (require :src.transform))

(fn lower [source ?extra]
  (local warnings [])
  (local ctx {:rename (fn [s] s)
              :warn (fn [t m] (table.insert warnings [t m]))
              :fail (fn [t m]
                      (error (string.format "%s:%d:%d: %s" t.file t.line t.col
                                            m) 0))})
  (each [k v (pairs (or ?extra {}))]
    (tset ctx k v))
  (local ts (lex source :test.lua))
  (transform (parse ts) ts ctx)
  (values (emit ts) warnings))

(fn test []
  (each [_ [source expected] (ipairs [["return ~a, a ~ b, c // d"
                                       "return~a,a^^b,c\\d"]
                                      ["return 0x1.fp3,3.5e1,4E-2,0xdead"
                                       "return 15.5,35,0.04,0xdead"]
                                      ["return '\\u{e9}\\0', [==[a [[ b]==]"
                                       "return\"\\195\\169\\000\",[==[a [[ b]==]"]
                                      ["local <const> a,b=1,2;local c <const> =3"
                                       "local a,b=1,2;local c=3"]
                                      ["global a=2;global b;global *" "a=2;;"]
                                      ["function f(a,...args) return args.n end"
                                       "function f(a,...) local args=pack(...);return args.n end"]
                                      ["return math.floor,math.ceil,math.abs,math.sqrt"
                                       "return flr,ceil,abs,sqrt"]
                                      ["return math.max(1,math.min(2,3,4),5,6),math.min(1,2)"
                                       "return max(max(max(1,min(min(2,3),4)),5),6),min(1,2)"]
                                      ["return table.pack,table.unpack,table.remove(a),table.remove(b,i)"
                                       "return pack,unpack,deli(a),deli(b,i)"]
                                      ["table.insert(t,v);table.insert(t,2,string.char(x))"
                                       "add(t,v);add(t,chr(x),2)"]
                                      ["return table.create(4),table.create(4).x"
                                       "return{},({}).x"]
                                      ["return tostring,tonumber,string.sub,string.byte,string.char"
                                       "return tostr,tonum,sub,ord,chr"]
                                      ["local math=math.floor;return math.floor"
                                       "local math=flr;return math.floor"]
                                      ["repeat local pcall=1 until pcall"
                                       "repeat local pcall=1 until pcall"]
                                      ["for math in math.min do f(math.floor) end;return math.floor"
                                       "for math in min do f(math.floor)end;return flr"]
                                      ["local function pcall(io) return pcall(io) end"
                                       "local function pcall(io)return pcall(io)end"]])]
    (local actual (lower source))
    (assert (= actual expected) (.. source " => " actual " != " expected)))
  (each [_ [source expected] (ipairs [["return button.left,button.right,(button).up,button['down'],button[(\"o\")],button['\\120']"
                                       "return 0,1,2,3,4,5"]
                                      ["local id=button.left;return {id=button.x,[button.o]=btnp(button.up,1),btn(0)}"
                                       "local id=0;return{id=5,[4]=btnp(2,1),btn(0)}"]
                                      ["return not button.left or button.right..button.up^button.down"
                                       "return not 0 or 1 .. 2^3"]
                                      ["-- button.nope\nreturn {button='button.up'},obj.button.left"
                                       "return{button='button.up'},obj.button.left"]
                                      ["local button={left=button.x};button={};return button.left"
                                       "local button={left=5};button={};return button.left"]
                                      ["for button in f(button.o) do use(button.a) end;return button.right"
                                       "for button in f(4)do use(button.a)end;return 1"]
                                      ["function f(button) return button.a end;return button.up"
                                       "function f(button)return button.a end;return 2"]
                                      ["function f() return button.left end;button={left=9}"
                                       "function f()return button.left end;button={left=9}"]
                                      ["return screen.width,(screen)['height'],not screen.height or screen.width..button.x"
                                       "return 128,128,not 128 or 128 .. 5"]
                                      ["return {screen='screen.width'},obj.screen.height -- screen.bad"
                                       "return{screen='screen.width'},obj.screen.height"]
                                      ["local screen={w=screen.width};return screen.bad,button.x"
                                       "local screen={w=128};return screen.bad,5"]
                                      ["function f(screen) return screen.bad end;return screen.height"
                                       "function f(screen)return screen.bad end;return 128"]
                                      ["function f() return screen.bad,button.x end;screen={}"
                                       "function f()return screen.bad,5 end;screen={}"]
                                      ["function f() return button.bad,screen.width end;button={}"
                                       "function f()return button.bad,128 end;button={}"]
                                      ["return palette.black,palette.dark_blue,palette.dark_purple,palette.dark_green,palette.brown,palette.dark_gray,palette.light_gray,palette.white,palette.red,palette.orange,palette.yellow,palette.green,palette.blue,palette.lavender,palette.pink,(palette)['peach']"
                                       "return 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15"]
                                      ["local palette={tint=palette.red};color(n);pal(palette.tint,2)"
                                       "local palette={tint=8};color(n);pal(palette.tint,2)"]
                                      ["function f() return palette.custom,screen.width end;palette={}"
                                       "function f()return palette.custom,128 end;palette={}"]
                                      ["global button;function button:jump() end"
                                       ";function button:jump()end"]])]
    (local actual (lower source))
    (assert (= actual expected) (.. source " => " actual)))
  (each [_ [source message] (ipairs [["return button.Left"
                                      "unknown named button: Left"]
                                     ["return button['fire']"
                                      "unknown named button: fire"]
                                     ["return button[left]"
                                      "static button name"]
                                     ["return palette.Red"
                                      "unknown palette field: Red"]
                                     ["return palette[k]"
                                      "palette requires a static field name"]
                                     ["return palette"
                                      "namespace, not a value"]
                                     ["palette.red=1"
                                      "cannot write a palette constant"]
                                     ["return palette.red()"
                                      "not a table or function"]
                                     ["return screen.Width"
                                      "unknown screen field: Width"]
                                     ["return screen[key]" "requires a static"]
                                     ["return screen" "namespace, not a value"]
                                     ["screen.height=2"
                                      "cannot write a screen constant"]
                                     ["return screen.width()"
                                      "not a table or function"]
                                     ["return screen.width.x"
                                      "not a table or function"]
                                     ["return (button)"
                                      "namespace, not a value"]
                                     ["use(button)" "namespace, not a value"]
                                     ["other,button.x=1,2" "cannot write"]
                                     ["button['x']=2" "cannot write"]
                                     ["function button.x() end" "cannot write"]
                                     ["return button.x()"
                                      "not a table or function"]])]
    (local (ok err) (pcall lower source {:rename string.lower}))
    (assert (and (not ok) (err:match "test%.lua:1:%d+: ")
                 (err:find message 1 true)) source))
  (let [out (lower "local n=0;local t={};local function pos() n=n+1;return 1 end;local function val() return n end; table.insert(t,pos(),val());local a=table.create(pos());return t[1],n,#a")
        env {:add (fn [t v i] (table.insert t i v))}
        (value effects size) ((assert (load out "effects" :t env)))]
    (assert (and (= value 1) (= effects 2) (= size 0))))
  (assert (not (pcall lower "return ('abc'):find('a')")))
  (each [_ name (ipairs [:_G
                         :io
                         :os.time
                         :debug
                         :package.path
                         :bit32.band
                         :utf8
                         :pcall
                         :xpcall
                         :dofile
                         :loadfile
                         :loadstring
                         :string.match
                         :string.gsub
                         :string.find
                         :string.gmatch
                         :string.format
                         :table.concat])]
    (local (ok msg) (pcall lower (.. "return " name)))
    (assert (and (not ok) (msg:find "test.lua:1:8:" 1 true)) name))
  (each [_ [source col] (ipairs [["local x <close> = nil" 12]
                                 ["local <close> x = nil" 10]])]
    (local (ok err) (pcall lower (.. "\n  " source)))
    (assert (and (not ok) (err:find (.. "test.lua:2:" col ":") 1 true)
                 (err:find "close" 1 true)) source))
  (local (output warnings)
         (lower "return -32768,32768,-32769,math.sin,math.cos,math.atan"))
  (assert (= 5 (length warnings)) output)
  (each [i [col word] (ipairs [[15 "16.16"]
                               [22 "16.16"]
                               [28 "turn"]
                               [37 "turn"]
                               [46 "turn"]])]
    (local [t msg] (. warnings i))
    (assert (and (= t.file :test.lua) (= t.line 1) (= t.col col)
                 (msg:find word 1 true)) msg))
  (each [_ [source col result] (ipairs [["32767+1" 6 32768]
                                        ["-32768-1" 7 -32769]
                                        ["(-32768)*(-1)" 9 32768]
                                        ["-(200)*(200)" 7 -40000]])]
    (local input (.. "return\n" source))
    (local (out ws) (lower input))
    (assert (= out input) out)
    (assert (= 1 (length ws)) source)
    (local [t msg] (. ws 1))
    (assert (and (= t.file :test.lua) (= t.line 2) (= t.col col)
                 (msg:find (tostring result) 1 true) (msg:find "16.16" 1 true)
                 (msg:find "rescale" 1 true)) msg))
  (each [_ source (ipairs ["32766+1"
                           "-32767-1"
                           "-32768*1"
                           "32767+-32768"
                           "-32768-(-32768)"
                           "32767*0"
                           "x+32767"
                           "-32768*x"
                           "(128+128)*256"
                           "0x7fff+1"
                           "32767.5+1"
                           "32767/1"])]
    (local (_ ws) (lower (.. "return " source)))
    (assert (= 0 (length ws)) source))
  (each [_ source (ipairs ["32768+1" "1*(-32769)"])]
    (local (_ ws) (lower (.. "return " source)))
    (assert (= 1 (length ws)) source)
    (assert (string.find (. ws 1 2) "numeric literal" 1 true) source))
  (var used 0)
  (assert (= "return _concat"
             (lower "return table.concat"
                    {:shims true
                     :concat_name :_concat
                     :use_concat (fn [] (set used (+ used 1)))})))
  (assert (= used 1))
  (assert (= "local table=t;return table.concat"
             (lower "local table=t;return table.concat"
                    {:shims true :use_concat (fn [] (error "unexpected shim"))})))
  (assert (= "local _p8_flr=2;return _p8_flr,flr(2)"
             (lower "local flr=2;return flr,math.floor(2)" {:fresh (fn [s] s)})))
  (local bundle {:require_module (fn [s] (assert (= s :dep)) :_module)})
  (assert (= "local require=_module;return require(x)"
             (lower "local require=require('d\\101p');return require(x)" bundle)))
  (assert (not (pcall lower "return require(x)" bundle)))
  (assert (= "return require(x)" (lower "return require(x)")))
  (assert (= "function obj:method(...) local args=pack(...);return{field=self:method(args.field)}end"
             (lower "function Obj:Method(...Args) return {Field=self:Method(Args.Field)} end"
                    {:rename string.lower}))))

test
