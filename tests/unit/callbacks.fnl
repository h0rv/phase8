(local {: compile} (require :src.bundler))
(local {: lex} (require :src.lexer))
(local {: parse} (require :src.parser))

(fn test []
  (local root (os.tmpname))
  (os.remove root)
  (assert (os.execute (string.format "mkdir %q" root)))
  (local entry (.. root "/main.lua"))

  (fn save [path text]
    (let [f (assert (io.open path :w))]
      (assert (f:write text))
      (assert (f:close))))

  (fn run [source ?env ?opts]
    (save entry source)
    (let [out (compile entry (or ?opts {}))
          env (or ?env {})]
      ((assert (load out :callbacks :t env)))
      (values env out)))

  (fn suite []
    (save entry "local function _draw() return _G._draw end")
    (let [(ok err) (pcall compile entry {})]
      (assert (and (not ok) (string.find err "_G is not supported" 1 true))
              (tostring err)))
    ;; Intercept every global write, including overwrites. Checking only the
    ;; final environment would miss a module publishing _draw before the entry.
    (save (.. root "/dep.lua")
          "local function _draw() return 10 end; local function _update60() return 20 end; return _draw()+_update60()")
    (let [writes []
          globals {}
          env (setmetatable {}
                            {:__index globals
                             :__newindex (fn [_ k v]
                                           (table.insert writes k)
                                           (tset globals k v))})]
      (run "local dep=require 'dep'; local function helper() return dep+1 end; local function _draw() return helper() end"
           env)
      (assert (and (= 1 (length writes)) (= :_draw (. writes 1)))
              (.. "unexpected exports: " (table.concat writes ",")))
      (assert (= 31 (env._draw))))
    (let [env (run "local function _init() return 1 end
local _update=function() return _init()+1 end
local _update60
_update60=function(n) if n==0 then return _update() end return 1+_update60(n-1) end
function _draw() return _update60(3) end")]
      (assert (= 1 (env._init)))
      (assert (= 2 (env._update)))
      (assert (= 4 (env._update60 2)))
      (assert (= 5 (env._draw))))
    (let [env (run "local function _draw(n) if n==0 then return 1 end return n*_draw(n-1) end
local obj={base=2}
function obj:_draw(_draw) return self.base+_draw end
local saved
do
  local _draw=7
  local function capture() return _draw end
  local _draw=_draw+1
  saved=function() return capture()*10+_draw end
end
local function _update() return saved()+obj:_draw(3)+_draw(4) end")]
      (assert (= 6 (env._draw 3)))
      (assert (= 107 (env._update))))
    (let [env (run "local function _draw() return 3 end
local before=function() return _draw() end
local function _draw() return 8 end
local function _init() return 10*before()+_draw() end")]
      (assert (= 8 (env._draw)) "the last entry callback was not exported")
      (assert (= 38 (env._init))
              "a later declaration changed an earlier closure"))
    (let [env (run "local function _init() return _draw() end; local function _draw() return 4 end")]
      (assert (= 4 (env._init))))
    (let [env (run "local x=12; local x,_draw=3,function() return x end; local function _update() return x end")]
      (assert (and (= 12 (env._draw)) (= 3 (env._update)) (= nil env.x))))
    (save entry "local function _draw() return _G end")
    (let [(ok err) (pcall compile entry {})]
      (assert (and (not ok) (err:find "_G is not supported" 1 true))))
    (let [native-cls (fn [] 10)
          env (run "local function native() return cls()+math.floor(2.9) end
local function cls() return 3 end
local function flr() return 7 end
local function _draw() return native()+cls()+flr()+math.floor(4.9) end"
                   {:cls native-cls :flr math.floor})]
      (assert (and (= native-cls env.cls) (= math.floor env.flr)))
      (assert (= 26 (env._draw))))
    (let [env (run "local function _DRAW() return 9 end; local function _draw() return _DRAW()+1 end"
                   {} {:lowercase true})]
      (assert (= 10 (env._draw))))
    ;; Even without a literal _draw in the source, the console owns that slot.
    (let [env (run "function _DRAW() return 9 end; result=_DRAW()" {}
                   {:lowercase true})]
      (assert (= 9 env.result))
      (assert (= nil env._draw) "case folding invented a callback"))
    ;; A copied local or a trampoline also passes a simple invocation test.
    ;; Allow a forward declaration to clear the slot before its definition.
    (each [_ source (ipairs ["local function _draw() return 42 end"
                             "local _draw=function() return 42 end"
                             "local _draw; _draw=function() return 42 end"])]
      (let [(env out) (run source)
            block (parse (lex out entry))
            stmt (. block (length block))
            first (. block 1)
            forward? (and (= 2 (length block)) (= :assign first.tag)
                          (= :_draw (. first.targets 1 :name))
                          (= :nil (. first.values 1 :tag)))
            func (case stmt.tag :funcstmt stmt.func :assign (. stmt.values 1))]
        (assert (= 42 (env._draw)))
        (assert (and (or (= 1 (length block)) forward?) func
                     (= :function func.tag)
                     (= :number (. func.body 1 :values 1 :tag)))
                out))))

  (let [(ok err) (pcall suite)]
    (os.execute (string.format "rm -rf %q" root))
    (assert ok err)))

test
